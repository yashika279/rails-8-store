class User < ApplicationRecord
  rolify
  has_secure_password

  has_many :sessions, dependent: :destroy
  has_many :wishlists, dependent: :destroy
  has_many :addresses, dependent: :destroy
  has_many :orders, dependent: :restrict_with_exception

  has_one :cart, dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :email_address, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :name, length: { maximum: 100 }, allow_blank: true
  validates :phone, length: { maximum: 20 }, allow_blank: true

  after_commit :create_default_cart, on: :create

  private

  def create_default_cart
    create_cart unless cart
  end
end
