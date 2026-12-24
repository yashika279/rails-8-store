# Tenant databases. The list of tenants comes from the platform console.
#
#   bin/rails tenants:list      every tenant and whether its database exists
#   bin/rails tenants:prepare   create missing databases (with the schema), migrate the rest
#   bin/rails tenants:migrate   run pending migrations in every tenant database
#   bin/rails "tenants:seed[paws-threads]"  run db/seeds.rb in one tenant's database
#
# After adding a migration: `bin/rails db:migrate` (updates db/schema.rb from
# the template database), then `bin/rails tenants:migrate`.
namespace :tenants do
  def each_tenant_database(include_missing: false)
    Platform.client.tenants.reject(&:archived?).each do |tenant|
      exists = TenantDatabase.exists?(tenant)
      next unless exists || include_missing

      yield tenant, exists
    end
  end

  # Runs the block with ActiveRecord::Base (migrations, schema loading)
  # connected to the tenant's database, then reconnects to the primary.
  def with_tenant_connection(tenant)
    primary = ActiveRecord::Base.connection_db_config
    ActiveRecord::Base.establish_connection(TenantDatabase.config_for(tenant))
    yield
  ensure
    ActiveRecord::Base.establish_connection(primary)
  end

  def migrate_tenant(tenant)
    with_tenant_connection(tenant) do
      pending = ActiveRecord::Base.connection_pool.migration_context.migrate
      puts "  #{tenant.database_name}: #{pending.empty? ? "up to date" : "ran #{pending.size} migration(s)"}"
    end
  end

  desc "List tenants from the platform and whether each has a database"
  task list: :environment do
    each_tenant_database(include_missing: true) do |tenant, exists|
      puts format("%-22s %-12s %-26s %s", tenant.slug, tenant.status, tenant.database_name, exists ? "ready" : "missing")
    end
  end

  desc "Create missing tenant databases with the current schema; migrate existing ones"
  task prepare: :environment do
    each_tenant_database(include_missing: true) do |tenant, exists|
      if exists
        migrate_tenant(tenant)
      else
        config = TenantDatabase.config_for(tenant)
        ActiveRecord::Tasks::DatabaseTasks.create(config)
        with_tenant_connection(tenant) do
          ActiveRecord::Schema.verbose = false
          ActiveRecord::Tasks::DatabaseTasks.load_schema(config, :ruby, Rails.root.join("db/schema.rb").to_s)
        end
        puts "  #{tenant.database_name}: created with the current schema"
      end
    end
  end

  desc "Run db/seeds.rb in one tenant's database, e.g. tenants:seed[paws-threads]"
  task :seed, [ :slug ] => :environment do |_task, args|
    tenant = Platform.client.tenant(args[:slug].to_s) || abort("No tenant #{args[:slug].inspect} on the platform")
    Current.set(tenant: tenant) do
      TenantDatabase.with(tenant) { load Rails.root.join("db/seeds.rb") }
    end
  end

  desc "Run pending migrations in every tenant database"
  task migrate: :environment do
    each_tenant_database { |tenant, _| migrate_tenant(tenant) }
  end
end
