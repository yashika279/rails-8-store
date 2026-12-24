require "test_helper"

# Creates a real database, so no test transaction (CREATE DATABASE can't run in one).
class TenantProvisionerTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    @tenant = platform.add_tenant(slug: "new-shop", name: "New Shop", status: "provisioning",
                                  database_name: "store_provision_test_#{Process.pid}")
  end

  teardown do
    ActiveRecord::Base.connection_handler.remove_connection_pool(ActiveRecord::Base.name, role: :writing, shard: @tenant.database_name.to_sym)
    ActiveRecord::Base.lease_connection.execute("DROP DATABASE IF EXISTS #{@tenant.database_name}")
  end

  test "creates the database with the full schema and an admin account for the owner" do
    primary = TenantDatabase.current
    steps = TenantProvisioner.new(@tenant).provision!

    assert_equal({ "database" => "created", "owner" => "created" }, steps)
    assert_equal primary, TenantDatabase.current, "still connected to the primary afterwards"

    TenantDatabase.with(@tenant) do
      assert_equal ActiveRecord::Base.lease_connection.tables.sort, ApplicationRecord.lease_connection.tables.sort
      owner = User.sole
      assert_equal [ "owner@new-shop.test", "Owner" ], [ owner.email_address, owner.name ]
      assert owner.has_role?(:admin)
      assert_equal 0, Product.count
    end
  end

  test "running it again changes nothing" do
    TenantProvisioner.new(@tenant).provision!
    steps = TenantProvisioner.new(@tenant).provision!

    assert_equal({ "database" => "existed", "migrations_run" => 0, "owner" => "existed" }, steps)
    TenantDatabase.with(@tenant) { assert_equal 1, User.count }
  end
end
