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
  OPEN_STATUSES = %w[pending confirmed].freeze

  # Where the store can move an order from each status.
  NEXT_STATUSES = {
    "pending" => %w[confirmed cancelled],
    "confirmed" => %w[shipped cancelled],
    "shipped" => %w[delivered],
    "delivered" => [],
    "cancelled" => []
  }.freeze

  # Statuses the customer gets an email about.
  NOTIFY_STATUSES = %w[shipped delivered cancelled].freeze

  class InvalidTransition < StandardError; end

  validates :total_amount, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :shipping_name, :shipping_phone, :shipping_address_line_1,
            :shipping_city, :shipping_state, :shipping_postal_code,
            presence: true
  validates :payment_method, inclusion: { in: PAYMENT_METHODS }
  validates :status, presence: true
  validates :carrier, :tracking_number, length: { maximum: 100 }
  validates :cancel_reason, length: { maximum: 255 }

  scope :to_handle, -> { where(status: OPEN_STATUSES) } # waiting for the store to ship

  def next_statuses
    NEXT_STATUSES.fetch(status, [])
  end

  def can_move_to?(new_status)
    next_statuses.include?(new_status.to_s)
  end

  # Moves the order on and tells the customer. Cancelling puts the items back in stock.
  def move_to!(new_status, carrier: nil, tracking_number: nil, cancel_reason: nil)
    new_status = new_status.to_s
    raise InvalidTransition, "A #{status} order can't be marked #{new_status}" unless can_move_to?(new_status)

    transaction do
      case new_status
      when "shipped"
        update!(status: new_status, shipped_at: Time.current,
                carrier: carrier.presence, tracking_number: tracking_number.presence)
      when "delivered"
        update!(status: new_status, delivered_at: Time.current)
      when "cancelled"
        update!(status: new_status, cancelled_at: Time.current, cancel_reason: cancel_reason.presence)
        restock!
      else
        update!(status: new_status)
      end
    end

    OrderMailer.with(order: self).status_update.deliver_later if new_status.in?(NOTIFY_STATUSES)
    true
  end

  def item_count
    order_items.sum(&:quantity)
  end

  def customer_email
    user.email_address
  end

  private
    def restock!
      order_items.each do |item|
        product = Product.lock.find(item.product_id)
        product.update!(inventory_count: product.inventory_count + item.quantity)
      end
    end
end
