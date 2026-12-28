class OrderMailer < ApplicationMailer
  helper :application

  SUBJECTS = {
    "shipped" => "Your order #%{id} is on its way",
    "delivered" => "Your order #%{id} was delivered",
    "cancelled" => "Your order #%{id} was cancelled"
  }.freeze

  def status_update
    @order = params[:order]
    subject = format(SUBJECTS.fetch(@order.status), id: @order.id)
    mail to: @order.customer_email, subject: "#{subject} · #{Current.tenant&.name || "our store"}"
  end
end
