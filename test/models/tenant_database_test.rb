require "test_helper"

# Uses a real second database, so it can't run inside a test transaction
# (CREATE DATABASE isn't allowed in one).
class TenantDatabaseTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  setup do
    @tenant = platform.add_tenant(slug: "isolated-shop", database_name: "store_isolation_test_#{Process.pid}")
    ActiveRecord::Base.lease_connection.execute("CREATE DATABASE #{@tenant.database_name}")
    TenantDatabase.with(@tenant) do
      ApplicationRecord.lease_connection.create_table(:categories) do |t|
        t.string :name
        t.string :slug
        t.timestamps
      end
    end
  end

  teardown do
    ActiveRecord::Base.connection_handler.remove_connection_pool(ActiveRecord::Base.name, role: :writing, shard: @tenant.database_name.to_sym)
    ActiveRecord::Base.lease_connection.execute("DROP DATABASE IF EXISTS #{@tenant.database_name}")
  end

  test "app models, rich text and uploads switch to the tenant's database; nothing else does" do
    primary = TenantDatabase.current

    TenantDatabase.with(@tenant) do
      [ Category, User, ActionText::RichText, ActiveStorage::Blob ].each do |model|
        assert_equal @tenant.database_name, model.connection_db_config.database, model.name
      end
      assert_equal primary, ActiveRecord::Base.connection_db_config.database
    end

    assert_equal primary, Category.connection_db_config.database
  end

  test "data written for one tenant is invisible to the others" do
    fixture_count = Category.count

    TenantDatabase.with(@tenant) do
      assert_equal 0, Category.count
      Category.create!(name: "Only here", slug: "only-here")
      assert_equal 1, Category.count
    end

    assert_equal fixture_count, Category.count
    assert_not Category.exists?(slug: "only-here")
  end

  test "requests for an open store run in its database, with Current.tenant set" do
    seen = nil
    app = ->(_env) { seen = [ Current.tenant&.slug, Category.connection_db_config.database ]; [ 200, {}, [] ] }

    TenantMiddleware.new(app).call(Rack::MockRequest.env_for("http://isolated-shop.localhost/"))

    assert_equal [ "isolated-shop", @tenant.database_name ], seen
  end

  test "requests for a closed store never touch its database" do
    platform.add_tenant(slug: "closed-shop", status: "suspended", database_name: "store_does_not_exist")
    seen = nil
    app = ->(env) { seen = [ env[TenantMiddleware::TENANT].status, Category.connection_db_config.database ]; [ 503, {}, [] ] }

    TenantMiddleware.new(app).call(Rack::MockRequest.env_for("http://closed-shop.localhost/"))

    assert_equal [ "suspended", TenantDatabase.current ], seen
  end
end
