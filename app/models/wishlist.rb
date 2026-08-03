class Wishlist < ApplicationRecord
  belongs_to :user
  belongs_to :product

  validates :product_id, uniqueness: { scope: :user_id }
  validates :quantity, numericality: { greater_than: 0 }, allow_nil: true
end
