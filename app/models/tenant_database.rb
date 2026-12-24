# Every tenant has its own PostgreSQL database (named by the platform, e.g.
# store_paws_threads) with the same schema. TenantDatabase.with(tenant)
# runs a block against it:
#
#   TenantDatabase.with(Current.tenant) { Product.count }
#
# A connection pool per tenant database is created the first time it is
# needed, using the primary database's settings (host, user, password) with
# the tenant's database name. Idle connections are closed by the pool reaper.
#
# Outside of .with, models use the primary database from database.yml, which
# only holds the schema (it is what `bin/rails db:migrate` updates and dumps
# to db/schema.rb).
module TenantDatabase
  extend self

  # Everything that holds tenant data. Solid Queue/Cache/Cable records are not
  # here: those databases are shared by all tenants.
  def switched_classes
    [ ApplicationRecord, ActiveStorage::Record, ActionText::Record ]
  end

  def with(tenant, &block)
    ActiveRecord::Base.connected_to_many(switched_classes, role: :writing, shard: shard_for(tenant), &block)
  end

  # The name of the database models are using right now.
  def current
    ApplicationRecord.connection_db_config.database
  end

  # The primary database's config as actually connected (in parallel tests
  # that's the worker's copy, e.g. store_test-2).
  def primary_config
    ActiveRecord::Base.connection_pool.db_config
  end

  def config_for(tenant)
    ActiveRecord::DatabaseConfigurations::HashConfig.new(
      Rails.env, "tenant_#{tenant.slug}", primary_config.configuration_hash.merge(database: tenant.database_name)
    )
  end

  def exists?(tenant)
    ActiveRecord::Base.connection_pool.with_connection do |connection|
      connection.select_value("SELECT 1 FROM pg_database WHERE datname = #{connection.quote(tenant.database_name)}").present?
    end
  end

  private
    POOL_LOCK = Mutex.new

    # The shard key is the database name. A tenant that uses the primary
    # database itself (as tests do) needs no extra pool.
    def shard_for(tenant)
      raise ArgumentError, "tenant has no database" if tenant&.database_name.blank?
      return ActiveRecord::Base.default_shard if tenant.database_name == primary_config.database

      shard = tenant.database_name.to_sym
      POOL_LOCK.synchronize do
        handler = ActiveRecord::Base.connection_handler
        unless handler.retrieve_connection_pool(ActiveRecord::Base.name, role: :writing, shard: shard)
          handler.establish_connection(config_for(tenant), owner_name: ActiveRecord::Base, role: :writing, shard: shard)
        end
      end
      shard
    end
end
