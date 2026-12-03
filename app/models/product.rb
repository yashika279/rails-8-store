class Product < ApplicationRecord
  has_rich_text :description

  belongs_to :category
  has_one :product_dimension, dependent: :destroy
  has_many :product_images, dependent: :destroy
  has_many :reviews, dependent: :destroy

  has_many :product_tags, dependent: :destroy
  has_many :tags, through: :product_tags
  has_many :cart_items, dependent: :destroy
  has_many :order_items, dependent: :restrict_with_exception
  has_many :subscribers, dependent: :destroy

  validates :title, presence: true
  validates :price, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :inventory_count, numericality: { greater_than_or_equal_to: 0 }
  validates :discount_percentage,
            numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 },
            allow_nil: true

  after_update_commit :notify_subscribers, if: :back_in_stock?

  # Index only when OpenSearch is configured (set OPENSEARCH_URL in production).
  searchkick callbacks: (ENV["OPENSEARCH_URL"].present? ? :async : false)

  def back_in_stock?
    inventory_count_previously_was.to_i.zero? && inventory_count.positive?
  end

  def notify_subscribers
    subscribers.find_each do |subscriber|
      ProductMailer.with(product: self, subscriber: subscriber).in_stock.deliver_later
    end
  end

  def search_data
    {
      title: title,
      description: description.to_plain_text,
      category: category&.name,
      price: price
    }
  end

  def discounted_price
    return price.to_d if discount_percentage.blank?

    price.to_d - (price.to_d * discount_percentage.to_d / 100)
  end

  def in_stock?
    inventory_count.to_i.positive?
  end

  # Uses preloaded reviews when available (product listings use includes(:reviews))
  # so cards don't fire one AVG query each.
  def average_rating
    if reviews.loaded?
      return 0.0 if reviews.empty?

      (reviews.sum { |r| r.rating.to_f } / reviews.size).round(1)
    else
      reviews.average(:rating).to_f.round(1)
    end
  end

  def discounted?
    discount_percentage.to_d.positive?
  end

  # Whole-number discount for badges ("12% off"); 0 for tiny discounts.
  def discount_percent
    discount_percentage.to_d.round.to_i
  end

  def savings
    price.to_d - discounted_price
  end

  # All images for the gallery, thumbnail first, without duplicates.
  def gallery_images
    ([ thumbnail ] + product_images.map(&:image_url)).compact_blank.uniq
  end
end
