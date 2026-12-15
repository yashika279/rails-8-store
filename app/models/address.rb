class Address < ApplicationRecord
  belongs_to :user

  validates :full_name,
            :phone,
            :address_line_1,
            :city,
            :state,
            :postal_code,
            presence: true

  enum :address_type,
  {
    home: "home",
    office: "office",
    other: "other"
  }

  before_create :default_if_first
  before_save :unset_other_defaults,
              if: :default?
  after_destroy_commit :promote_new_default, if: :default?

  def make_default!
    update!(default: true)
  end

  def one_line
    [ address_line_1, address_line_2, city, state, postal_code ].compact_blank.join(", ")
  end

  private

  # A user's first address becomes their default.
  def default_if_first
    self.default = true unless user.addresses.where.not(id: nil).exists?
  end

  # Removing the default address makes the most recent remaining one the default.
  def promote_new_default
    user.addresses.order(created_at: :desc).first&.make_default!
  end

  def unset_other_defaults
    user.addresses
        .where.not(id: id)
        .update_all(default: false)
  end
end
