class Order < ApplicationRecord
  belongs_to :user
  has_many :order_items, dependent: :destroy

  enum :status, {
    pending: "pending",
    confirmed: "confirmed",
    shipped: "shipped",
    delivered: "delivered",
    cancelled: "cancelled"
  }, validate: true

  PAYMENT_METHODS = %w[cod].freeze

  validates :total_amount, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :shipping_name, :shipping_phone, :shipping_address_line_1,
            :shipping_city, :shipping_state, :shipping_postal_code,
            presence: true
  validates :payment_method, inclusion: { in: PAYMENT_METHODS }
  validates :status, presence: true
end
