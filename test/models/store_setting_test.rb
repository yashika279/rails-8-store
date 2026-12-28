require "test_helper"

class StoreSettingTest < ActiveSupport::TestCase
  test "defaults until the store saves its own: free delivery in 4 days, open for orders" do
    settings = StoreSetting.current

    assert settings.new_record?
    assert settings.always_free_delivery?
    assert_equal Date.new(2027, 1, 5), settings.estimated_delivery_date(Date.new(2027, 1, 1))
    assert_nil settings.checkout_problem(1)
  end

  test "delivery fee with a free delivery threshold" do
    settings = StoreSetting.new(delivery_fee: 40, free_delivery_threshold: 500)

    assert_equal 40, settings.delivery_fee_for(499.99)
    assert_equal 0, settings.delivery_fee_for(500)
    assert_equal BigDecimal("0.01"), settings.amount_to_free_delivery(499.99)
    assert_nil settings.amount_to_free_delivery(500)
  end

  test "a store has one settings row" do
    StoreSetting.create!
    assert_not StoreSetting.new.valid?
  end

  test "rejects nonsense" do
    settings = StoreSetting.new(delivery_fee: -1, delivery_days: 100, support_email: "nope")
    assert_not settings.valid?
    assert_equal %i[delivery_fee delivery_days support_email].sort, settings.errors.attribute_names.sort
  end

  test "blank text fields are saved as nil" do
    settings = StoreSetting.new(announcement: "  ", support_phone: " 98765 ")
    assert_nil settings.announcement
    assert_equal "98765", settings.support_phone
  end

  test "switching store forgets the cached settings" do
    Current.store_setting = StoreSetting.new(delivery_fee: 99)
    Current.tenant = nil
    assert_nil Current.store_setting
  end
end
