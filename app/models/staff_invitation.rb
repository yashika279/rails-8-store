# An invitation to join the store's staff (the admin role). The link in the
# email carries a signed token: it expires after VALID_FOR, stops working once
# accepted, and cancelling deletes the invitation so the token finds nothing.
class StaffInvitation < ApplicationRecord
  VALID_FOR = 7.days

  belongs_to :invited_by, class_name: "User"

  generates_token_for :acceptance, expires_in: VALID_FOR do
    accepted_at
  end

  normalizes :email_address, with: ->(email) { email.strip.downcase }
  normalizes :name, with: ->(name) { name.squish.presence }

  validates :email_address, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :name, length: { maximum: 100 }
  validate :not_already_staff, :one_open_invitation, on: :create

  scope :pending, -> { where(accepted_at: nil) }

  def self.find_by_token(token)
    pending.find_by_token_for(:acceptance, token)
  end

  def acceptance_token
    generate_token_for(:acceptance)
  end

  def existing_user
    User.find_by(email_address: email_address)
  end

  def send_email
    StaffMailer.with(invitation: self, token: acceptance_token).invitation.deliver_later
  end

  # Makes user staff. The user's email must be the invited one.
  def accept!(user)
    raise ArgumentError, "invitation is for #{email_address}" unless user.email_address == email_address

    transaction do
      user.add_role(:admin)
      update!(accepted_at: Time.current)
    end
  end

  private
    def not_already_staff
      errors.add(:email_address, "already belongs to a staff member") if existing_user&.has_role?(:admin)
    end

    def one_open_invitation
      if self.class.pending.where(email_address: email_address).exists?
        errors.add(:email_address, "has already been invited. Use Resend on the pending invitation")
      end
    end
end
