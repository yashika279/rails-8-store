# frozen_string_literal: true

# Idempotent seeds for local/dev and first production bootstrap.
# Override admin credentials with ADMIN_EMAIL / ADMIN_PASSWORD env vars.

# Store data belongs in a tenant's database, never in the schema-only primary.
if TenantDatabase.current == ActiveRecord::Base.configurations.configs_for(env_name: Rails.env, name: "primary").database
  puts "Skipping seeds: the primary database only holds the schema. Seed a tenant instead: bin/rails \"tenants:seed[slug]\""
  return
end

admin_email = ENV.fetch("ADMIN_EMAIL", "admin@store.local")
admin_password = ENV.fetch("ADMIN_PASSWORD", "ChangeMe123!")

admin = User.find_or_initialize_by(email_address: admin_email)
admin.name ||= "Store Admin"
admin.password = admin_password if admin.new_record? || ENV["ADMIN_PASSWORD"].present?
admin.save!
admin.add_role(:admin) unless admin.has_role?(:admin)

puts "Admin ready: #{admin.email_address}"
