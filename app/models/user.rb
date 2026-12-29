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

  scope :staff, -> { with_role(:admin) }

  # Shoppers: everyone who isn't store staff.
  scope :customers, -> { where.not(id: with_role(:admin).select(:id)) }
  scope :blocked, -> { where.not(blocked_at: nil) }

  def blocked?
    blocked_at.present?
  end

  # Blocked customers are signed out everywhere and can't sign in again.
  def block!
    transaction do
      update!(blocked_at: Time.current)
      sessions.destroy_all
    end
  end

  def staff?
    has_role?(:admin)
  end

  # The store owner (from the platform) always keeps their access.
  def store_owner?
    Current.tenant.present? && email_address == Current.tenant.owner_email.to_s.strip.downcase
  end

  def unblock!
    update!(blocked_at: nil)
  end

  private

  def create_default_cart
    create_cart unless cart
  end
end
