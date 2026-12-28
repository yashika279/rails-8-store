class Product < ApplicationRecord
  PHOTO_TYPES = %w[image/jpeg image/png image/webp].freeze
  MAX_PHOTO_SIZE = 5.megabytes
  MAX_PHOTOS = 10

  has_rich_text :description
  has_many_attached :photos # uploaded in the admin area; shown before image URLs

  belongs_to :category
  has_one :product_dimension, dependent: :destroy
  has_many :product_images, dependent: :destroy
  has_many :reviews, dependent: :destroy

  has_many :product_tags, dependent: :destroy
  has_many :tags, through: :product_tags
  has_many :cart_items, dependent: :destroy
  has_many :wishlists, dependent: :destroy
  has_many :order_items, dependent: :restrict_with_exception
  has_many :subscribers, dependent: :destroy

  validates :title, presence: true
  validates :price, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :inventory_count, numericality: { greater_than_or_equal_to: 0 }
  validates :discount_percentage,
            numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 },
            allow_nil: true
  validate :photos_acceptable

  # Hidden products (published: false) stay in old orders but not in the shop.
  scope :published, -> { where(published: true) }

  after_update_commit :notify_subscribers, if: :back_in_stock?

  # Index only when OpenSearch is configured (set OPENSEARCH_URL in production).
  # One index per tenant, e.g. products_paws-threads_production.
  searchkick callbacks: (ENV["OPENSEARCH_URL"].present? ? :async : false),
             index_name: -> { "products_#{Current.tenant&.slug || "none"}_#{Rails.env}" }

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
      price: price,
      published: published
    }
  end

  # Extra words a search term should also match (singular, lowercase).
  SEARCH_SYNONYMS = {
    "perfume" => %w[fragrance scent cologne],
    "scent" => %w[fragrance perfume],
    "cologne" => %w[fragrance],
    "mobile" => %w[smartphone phone],
    "cellphone" => %w[smartphone phone],
    "notebook" => %w[laptop],
    "sneaker" => %w[shoe],
    "spec" => %w[sunglass glass],
    "makeup" => %w[beauty],
    "cosmetic" => %w[beauty],
    "bike" => %w[motorcycle],
    "sofa" => %w[couch furniture],
    "couch" => %w[sofa furniture]
  }.freeze

  # Database search used when OpenSearch isn't configured. Every word in the
  # query must match the title, brand, category or description (any order,
  # case-insensitive; "shoes" also matches "shoe").
  def self.keyword_search(query)
    terms = search_terms(query)
    return none if terms.empty?

    terms.reduce(all) do |scope, term|
      words = [ term, *SEARCH_SYNONYMS.fetch(term, []) ]
      clause = words.map.with_index { |_, i| <<~SQL.squish }.join(" OR ")
        products.title ILIKE :q#{i}
        OR products.brand ILIKE :q#{i}
        OR products.category_id IN (SELECT id FROM categories WHERE name ILIKE :q#{i} OR slug ILIKE :q#{i})
        OR products.id IN (
          SELECT record_id FROM action_text_rich_texts
          WHERE record_type = 'Product' AND name = 'description' AND body ILIKE :q#{i}
        )
      SQL
      binds = words.each_with_index.to_h { |word, i| [ :"q#{i}", "%#{sanitize_sql_like(word)}%" ] }
      scope.where(clause, binds)
    end
  end

  # SQL that ranks title matches above brand/category/description matches.
  # Orders results so title matches rank above brand/category/description
  # matches. Search terms are passed as bind values, never interpolated.
  def self.order_by_search_relevance(query)
    terms = search_terms(query)
    return all if terms.empty?

    table = arel_table
    scores = terms.map do |term|
      like = "%#{sanitize_sql_like(term)}%"
      Arel::Nodes::Case.new
        .when(table[:title].matches(like, nil, false)).then(2)   # case-insensitive => ILIKE
        .when(table[:brand].matches(like, nil, false)).then(1)
        .else(0)
    end

    order(scores.reduce { |sum, score| Arel::Nodes::Addition.new(sum, score) }.desc)
  end

  def self.search_terms(query)
    query.to_s.downcase.scan(/[[:alnum:]]+/).uniq.first(8).map do |term|
      term.length > 3 ? term.singularize : term
    end
  end

  # "maskara" -> "mascara". Returns nil when every word is already known.
  def self.spelling_suggestion(query)
    words = query.to_s.downcase.scan(/[[:alnum:]]+/)
    return if words.empty?

    dictionary = (pluck(:title, :brand).flatten + Category.pluck(:name))
                   .compact.flat_map { |text| text.downcase.scan(/[[:alpha:]]{3,}/) }.uniq
    checker = DidYouMean::SpellChecker.new(dictionary: dictionary)

    corrected = words.map do |word|
      next word if word.length < 4 || dictionary.include?(word) || dictionary.include?(word.singularize)

      checker.correct(word).first || word
    end
    corrected.join(" ") unless corrected == words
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

  # Main image: the first uploaded photo, else the thumbnail URL. An
  # attachment or a URL string; image_tag takes both.
  def cover_image
    photos.first || thumbnail.presence
  end

  # Every image for the gallery: uploaded photos, then the thumbnail and other
  # image URLs, without duplicates.
  def gallery_images
    photos.to_a + ([ thumbnail ] + product_images.map(&:image_url)).compact_blank.uniq
  end

  private
    def photos_acceptable
      errors.add(:photos, "can be at most #{MAX_PHOTOS}") if photos.size > MAX_PHOTOS
      photos.each do |photo|
        unless photo.blob.content_type.in?(PHOTO_TYPES)
          errors.add(:photos, "must be JPEG, PNG or WebP (#{photo.filename} isn't)")
        end
        if photo.blob.byte_size > MAX_PHOTO_SIZE
          errors.add(:photos, "must be under #{MAX_PHOTO_SIZE / 1.megabyte} MB (#{photo.filename} is bigger)")
        end
      end
    end
end
