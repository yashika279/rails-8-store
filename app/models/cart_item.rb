class CartItem < ApplicationRecord
  belongs_to :cart
  belongs_to :product

  validates :product_id, uniqueness: { scope: :cart_id }
  validates :quantity, numericality: { greater_than: 0 }
  validate :quantity_within_stock

  def subtotal
    quantity * product.discounted_price
  end

  private

  def quantity_within_stock
    return if product.blank? || quantity.blank?
    return if quantity <= product.inventory_count

    errors.add(:quantity, "exceeds available stock (#{product.inventory_count})")
  end
end
