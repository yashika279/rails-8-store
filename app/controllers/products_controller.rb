class ProductsController < ApplicationController
  allow_unauthenticated_access only: %i[ index show search ]
  require_admin only: %i[ new create edit update destroy ]
  before_action :set_product, only: %i[ show edit update destroy ]
  before_action :page_unless_scrolling, only: %i[ index search ]

  PER_PAGE = 20
  FILTER_PARAMS = %w[query categories rating sort min_price max_price in_stock].freeze
  # Price after discount, so filters and sorting match the price customers see.
  DISCOUNTED_PRICE_SQL = "(products.price * (1 - COALESCE(products.discount_percentage, 0) / 100.0))".freeze

  def index
    @products = filtered(Product.includes(:category, :reviews)).page(params[:page]).per(PER_PAGE)
  end

  def show
  end

  def new
    @product = Product.new
  end

  def create
    @product = Product.new(product_params)
    if @product.save
      redirect_to @product, notice: "Product created successfully."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @product.update(product_params)
      redirect_to @product, notice: "Product updated successfully."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @product.destroy
    redirect_to products_path, notice: "Product deleted."
  end

  def search
    query = params[:query].to_s.strip

    @products = if query.blank?
      filtered(Product.includes(:category, :reviews))
        .page(params[:page]).per(PER_PAGE)
    elsif searchkick_usable?
      Product.search(query, page: params[:page], per_page: PER_PAGE)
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

  def set_product
    @product = Product.includes(:reviews, :product_images, :category).find(params[:id])
  end

  # OpenSearch only handles the plain query; when filters or sorting are
  # requested (or OpenSearch is unavailable) fall back to the database.
  def searchkick_usable?
    return false if ENV["OPENSEARCH_URL"].blank?
    return false if (FILTER_PARAMS - %w[query]).any? { |key| params[key].present? }

    true
  end

  def database_search(query)
    scope = Product.includes(:category, :reviews).keyword_search(query)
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

  def product_params
    params.expect(product: [
      :title,
      :description,
      :inventory_count,
      :price,
      :discount_percentage,
      :sku,
      :brand,
      :category_id,
      :thumbnail,
      :availability_status
    ])
  end
end
