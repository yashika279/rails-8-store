# Tenant databases. The list of tenants comes from the platform console.
#
#   bin/rails tenants:list      every tenant and whether its database exists
#   bin/rails tenants:prepare   create missing databases (with the schema), migrate the rest
#   bin/rails tenants:migrate   run pending migrations in every tenant database
#   bin/rails "tenants:provision[paws-threads]"  set up one store: database + owner account
#   bin/rails "tenants:seed[paws-threads]"       run db/seeds.rb in one tenant's database
#
# After adding a migration: `bin/rails db:migrate` (updates db/schema.rb from
# the template database), then `bin/rails tenants:migrate`.
namespace :tenants do
  def each_tenant(include_missing: false)
    Platform.client.tenants.reject(&:archived?).each do |tenant|
      exists = TenantDatabase.exists?(tenant)
      next unless exists || include_missing

      yield tenant, exists
    end
  end

  def find_tenant!(slug)
    tenant = Platform.client.tenant(slug.to_s) || abort("No tenant #{slug.inspect} on the platform")
    abort("#{tenant.slug} is archived") if tenant.archived?
    tenant
  end

  desc "List tenants from the platform and whether each has a database"
  task list: :environment do
    each_tenant(include_missing: true) do |tenant, exists|
      puts format("%-22s %-12s %-26s %s", tenant.slug, tenant.status, tenant.database_name, exists ? "ready" : "missing")
    end
  end

  desc "Create missing tenant databases with the current schema; migrate existing ones"
  task prepare: :environment do
    each_tenant(include_missing: true) do |tenant, _exists|
      steps = TenantProvisioner.new(tenant).prepare_database!
      puts "  #{tenant.database_name}: #{steps.map { |k, v| "#{k} #{v}" }.join(", ")}"
    end
  end

  desc "Run pending migrations in every tenant database"
  task migrate: :environment do
    each_tenant do |tenant, _exists|
      steps = TenantProvisioner.new(tenant).prepare_database!
      puts "  #{tenant.database_name}: #{steps["migrations_run"]} migration(s) run"
    end
  end

  desc "Set up one store: create/migrate its database and its owner's admin account"
  task :provision, [ :slug ] => :environment do |_task, args|
    steps = TenantProvisioner.new(find_tenant!(args[:slug])).provision!
    # Last line is read by Internal::ProvisioningsController
    puts "PROVISIONED #{steps.to_json}"
  end

  desc "Run db/seeds.rb in one tenant's database, e.g. tenants:seed[paws-threads]"
  task :seed, [ :slug ] => :environment do |_task, args|
    tenant = find_tenant!(args[:slug])
    Current.set(tenant: tenant) do
      TenantDatabase.with(tenant) { load Rails.root.join("db/seeds.rb") }
    end
  end
end
