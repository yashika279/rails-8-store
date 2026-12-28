# The store's own settings (one row in each store's database), edited at /admin/settings.
# The store's name comes from the platform, not from here.
class StoreSetting < ApplicationRecord
  validates :delivery_fee, numericality: { greater_than_or_equal_to: 0, less_than: 100_000 }
  validates :free_delivery_threshold, :min_order_amount,
            numericality: { greater_than: 0, less_than: 10_000_000 }, allow_nil: true
  validates :delivery_days, numericality: { only_integer: true, in: 0..60 }
  validates :support_email, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true
  validates :support_phone, length: { maximum: 20 }
  validates :business_address, length: { maximum: 500 }
  validates :closed_message, :announcement, length: { maximum: 200 }
  validate :only_one, on: :create

  normalizes :support_email, :support_phone, :closed_message, :announcement, with: ->(value) { value.strip.presence }

  # Settings for this request's store; unsaved defaults until an admin saves the form.
  def self.current
    Current.store_setting ||= first || new
  end

  # Fee for an order whose items come to subtotal.
  def delivery_fee_for(subtotal)
    free_delivery_for?(subtotal) ? 0.to_d : delivery_fee.to_d
  end

  def free_delivery_for?(subtotal)
    delivery_fee.to_d.zero? || (free_delivery_threshold.present? && subtotal.to_d >= free_delivery_threshold)
  end

  # Delivery is free on every order.
  def always_free_delivery?
    delivery_fee.to_d.zero?
  end

  # How much more the customer needs to add for free delivery, or nil.
  def amount_to_free_delivery(subtotal)
    return if free_delivery_for?(subtotal) || free_delivery_threshold.blank?

    free_delivery_threshold - subtotal.to_d
  end

  # Why a cart with this subtotal can't be checked out right now, or nil.
  def checkout_problem(subtotal)
    if !accepting_orders?
      closed_message.presence || "We're not taking orders right now. Please check back soon."
    elsif min_order_amount.present? && subtotal.to_d < min_order_amount
      "The minimum order is #{ActiveSupport::NumberHelper.number_to_currency(min_order_amount, unit: "₹")}. " \
        "Add #{ActiveSupport::NumberHelper.number_to_currency(min_order_amount - subtotal.to_d, unit: "₹")} more to check out."
    end
  end

  def estimated_delivery_date(from = Date.current)
    from.to_date + delivery_days.to_i
  end

  private
    def only_one
      errors.add(:base, "This store already has settings") if self.class.exists?
    end
end
