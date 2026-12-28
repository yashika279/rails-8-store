require "test_helper"

class OrderMailerTest < ActionMailer::TestCase
  test "shipped email has the tracking number" do
    order = orders(:one)
    order.update!(status: "shipped", carrier: "Delhivery", tracking_number: "DL123")
    mail = OrderMailer.with(order: order).status_update

    assert_equal [ "one@example.com" ], mail.to
    assert_match "Your order ##{order.id} is on its way", mail.subject
    assert_match "DL123", mail.text_part.body.to_s
    assert_match "Basic Tee", mail.html_part.body.to_s
  end

  test "cancelled email gives the reason" do
    order = orders(:one)
    order.update!(status: "cancelled", cancel_reason: "Out of stock")
    mail = OrderMailer.with(order: order).status_update

    assert_match "was cancelled", mail.subject
    assert_match "Out of stock", mail.text_part.body.to_s
  end
end
