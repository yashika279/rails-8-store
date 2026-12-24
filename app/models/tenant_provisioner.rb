# Sets up one tenant's database: creates it with the current schema (or
# migrates it if it already exists) and makes sure the store owner has an
# admin account.
#
# Loading the schema points ActiveRecord::Base at the tenant's database for a
# moment, which other threads would notice. So this only runs in one-off
# processes: rake tasks, and the provisioning endpoint starts it as a child
# process (see Internal::ProvisioningsController).
class TenantProvisioner
  attr_reader :tenant, :steps

  def initialize(tenant)
    @tenant = tenant
    @steps = {}
  end

  # Safe to run again: existing databases are migrated, existing owners kept.
  def provision!
    prepare_database!
    ensure_owner!
    steps
  end

  def prepare_database!
    if TenantDatabase.exists?(tenant)
      with_tenant_connection do
        ran = ActiveRecord::Base.connection_pool.migration_context.migrate
        steps["database"] = "existed"
        steps["migrations_run"] = ran.size
      end
    else
      ActiveRecord::Base.lease_connection.create_database(tenant.database_name)
      with_tenant_connection do
        ActiveRecord::Schema.verbose = false
        ActiveRecord::Tasks::DatabaseTasks.load_schema(TenantDatabase.config_for(tenant), :ruby, Rails.root.join("db/schema.rb").to_s)
      end
      steps["database"] = "created"
    end
    steps
  end

  # The owner signs in by using "Forgot password" on their store, so the
  # random password here is never shown to anyone.
  def ensure_owner!
    TenantDatabase.with(tenant) do
      owner = User.find_or_initialize_by(email_address: tenant.owner_email)
      steps["owner"] = owner.new_record? ? "created" : "existed"
      if owner.new_record?
        owner.name = tenant.owner_name
        owner.password = SecureRandom.base58(32)
        owner.save!
      end
      owner.add_role(:admin) unless owner.has_role?(:admin)
    end
    steps
  end

  private
    def with_tenant_connection
      primary = ActiveRecord::Base.connection_pool.db_config
      ActiveRecord::Base.establish_connection(TenantDatabase.config_for(tenant))
      yield
    ensure
      ActiveRecord::Base.establish_connection(primary)
    end
end
