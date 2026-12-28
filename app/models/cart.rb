class Cart < ApplicationRecord
  belongs_to :user
  has_many :cart_items, dependent: :destroy
  has_many :products, through: :cart_items

  validates :user_id, uniqueness: true

  def total_amount
    cart_items.includes(:product).sum do |item|
      item.product.discounted_price * item.quantity
    end
  end

  def delivery_fee
    StoreSetting.current.delivery_fee_for(total_amount)
  end

  # What the customer pays: items plus delivery.
  def grand_total
    total_amount + delivery_fee
  end

  def empty?
    cart_items.empty?
  end
end
