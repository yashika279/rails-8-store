class OrderMailerPreview < ActionMailer::Preview
  # http://localhost:3000/rails/mailers/order_mailer/status_update
  def status_update
    order = Order.where(status: Order::NOTIFY_STATUSES).last || Order.last
    OrderMailer.with(order: order).status_update
  end
end
