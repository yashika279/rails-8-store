require "test_helper"

class OrderTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  setup do
    @order = orders(:one) # confirmed: 1 × Basic Tee
    @product = products(:one)
  end

  test "moves forward only along the allowed steps" do
    assert_equal %w[shipped cancelled], @order.next_statuses
    assert_raises(Order::InvalidTransition) { @order.move_to!(:delivered) }
    assert @order.reload.confirmed?
  end

  test "shipping records the courier and tracking number and emails the customer" do
    assert_enqueued_emails 1 do
      @order.move_to!(:shipped, carrier: "Delhivery", tracking_number: "DL123")
    end
    @order.reload
    assert @order.shipped?
    assert_equal [ "Delhivery", "DL123" ], [ @order.carrier, @order.tracking_number ]
    assert @order.shipped_at
    assert_equal [], @order.next_statuses - [ "delivered" ]
  end

  test "confirming doesn't email" do
    order = orders(:two) # pending
    assert_no_enqueued_emails { order.move_to!(:confirmed) }
    assert order.reload.confirmed?
  end

  test "cancelling puts the items back in stock" do
    assert_difference -> { @product.reload.inventory_count }, 1 do
      @order.move_to!(:cancelled, cancel_reason: "Customer asked")
    end
    assert @order.reload.cancelled?
    assert_equal "Customer asked", @order.cancel_reason
    assert_empty @order.next_statuses
  end

  test "a shipped order can't be cancelled" do
    @order.move_to!(:shipped)
    assert_raises(Order::InvalidTransition) { @order.move_to!(:cancelled) }
  end
end
