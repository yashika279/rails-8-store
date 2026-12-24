require "test_helper"

class TenantTest < ActiveSupport::TestCase
  setup do
    @tenant = platform.add_tenant(slug: "paws-threads", name: "Paws & Threads",
                                  hostnames: %w[paws-threads.localhost shop.paws.test], database_name: "store_paws_threads",
                                  integrations: { "razorpay" => { "settings" => { "key_id" => "rzp_test_1" },
                                                                  "secrets" => { "key_secret" => "s3cret-value" }, "test_mode" => true } })
  end

  test "reads the platform's config" do
    assert @tenant.active?
    assert_equal "paws-threads.localhost", @tenant.primary_hostname
    assert_equal %w[paws-threads.localhost shop.paws.test], @tenant.hostnames
    assert_equal "store_paws_threads", @tenant.database_name
  end

  test "integrations give settings and secrets" do
    razorpay = @tenant.integration(:razorpay)

    assert_equal "rzp_test_1", razorpay.setting(:key_id)
    assert_equal "s3cret-value", razorpay.secret(:key_secret)
    assert razorpay.test_mode?
    assert_nil @tenant.integration(:stripe)
  end

  test "secrets never show up when inspected or logged" do
    [ @tenant.inspect, @tenant.to_s, @tenant.integration(:razorpay).inspect, @tenant.integrations.to_s ].each do |text|
      assert_not_includes text, "s3cret-value"
    end
  end
end
