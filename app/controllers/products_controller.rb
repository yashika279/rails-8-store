class ProductsController < ApplicationController
  allow_unauthenticated_access only: %i[ index show search ]
  before_action :set_product, only: :show
  before_action :page_unless_scrolling, only: %i[ index search ]

  PER_PAGE = 20
  FILTER_PARAMS = %w[query categories rating sort min_price max_price in_stock].freeze
  # Price after discount, so filters and sorting match the price customers see.
  DISCOUNTED_PRICE_SQL = "(products.price * (1 - COALESCE(products.discount_percentage, 0) / 100.0))".freeze

  def index
    @products = filtered(shop_products).page(params[:page]).per(PER_PAGE)
  end

  def show
  end

  def search
    query = params[:query].to_s.strip

    @products = if query.blank?
      filtered(shop_products)
        .page(params[:page]).per(PER_PAGE)
    elsif searchkick_usable?
      Product.search(query, where: { published: true }, page: params[:page], per_page: PER_PAGE)
    else
      results = database_search(query)

      # Nothing found: retry with spelling fixed ("maskara" -> "mascara"),
      # unless the user clicked "Search instead for ...".
      if results.total_count.zero? && params[:exact].blank? &&
         (suggestion = Product.spelling_suggestion(query))
        @corrected_query = suggestion
        results = database_search(suggestion)
      end

      results
    end

    render :index
  end

  private

  # Only infinite scroll asks for the turbo_stream fragment, by URL
  # (/products.turbo_stream?page=2). Requests that merely *accept*
  # turbo-stream, like Turbo following the redirect after signing in, get the
  # full page; otherwise the browser stays on the sign-in form.
  def page_unless_scrolling
    request.format = :html unless params[:format] == "turbo_stream"
  end

  # What customers can see: published products only.
  def shop_products
    Product.published.includes(:category, :reviews).with_attached_photos
  end

  def set_product
    @product = Product.published.includes(:reviews, :product_images, :category).with_attached_photos.find(params[:id])
  end

  # OpenSearch only handles the plain query; when filters or sorting are
  # requested (or OpenSearch is unavailable) fall back to the database.
  def searchkick_usable?
    return false if ENV["OPENSEARCH_URL"].blank?
    return false if (FILTER_PARAMS - %w[query]).any? { |key| params[key].present? }

    true
  end

  def database_search(query)
    scope = shop_products.keyword_search(query)
    scope = scope.order_by_search_relevance(query) if params[:sort].blank?
    filtered(scope).page(params[:page]).per(PER_PAGE)
  end

  def filtered(scope)
    if params[:categories].present?
      scope = scope.joins(:category).where(categories: { slug: params[:categories] })
    end

    if params[:min_price].present?
      scope = scope.where("#{DISCOUNTED_PRICE_SQL} >= ?", params[:min_price].to_d)
    end

    if params[:max_price].present?
      scope = scope.where("#{DISCOUNTED_PRICE_SQL} <= ?", params[:max_price].to_d)
    end

    scope = scope.where("products.inventory_count > 0") if params[:in_stock] == "1"

    if params[:rating].present?
      scope = scope.where(id: Review.group(:product_id)
                                    .having("AVG(rating) >= ?", params[:rating].to_i)
                                    .select(:product_id))
    end

    case params[:sort]
    when "price_asc"
      scope.order(Arel.sql("#{DISCOUNTED_PRICE_SQL} ASC"))
    when "price_desc"
      scope.order(Arel.sql("#{DISCOUNTED_PRICE_SQL} DESC"))
    when "rating"
      scope.order(Arel.sql("(SELECT AVG(reviews.rating) FROM reviews WHERE reviews.product_id = products.id) DESC NULLS LAST"))
    when "discount"
      scope.order(Arel.sql("COALESCE(products.discount_percentage, 0) DESC"))
    when "newest"
      scope.order(created_at: :desc)
    else
      scope.order(:id) # tie-breaker after any relevance ordering
    end
  end
end
