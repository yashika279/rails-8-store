# frozen_string_literal: true

# Idempotent seeds for local/dev and first production bootstrap.
# Override admin credentials with ADMIN_EMAIL / ADMIN_PASSWORD env vars.

admin_email = ENV.fetch("ADMIN_EMAIL", "admin@store.local")
admin_password = ENV.fetch("ADMIN_PASSWORD", "ChangeMe123!")

admin = User.find_or_initialize_by(email_address: admin_email)
admin.name ||= "Store Admin"
admin.password = admin_password if admin.new_record? || ENV["ADMIN_PASSWORD"].present?
admin.save!
admin.add_role(:admin) unless admin.has_role?(:admin)

puts "Admin ready: #{admin.email_address}"
