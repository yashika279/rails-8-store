class ProductsController < ApplicationController
  allow_unauthenticated_access only: %i[ index show search ]
  require_admin only: %i[ new create edit update destroy ]
  before_action :set_product, only: %i[ show edit update destroy ]

  def index
    @products = Product.includes(:category, :reviews)

    if params[:categories].present?
      @products = @products.joins(:category)
                           .where(categories: { slug: params[:categories] })
    end

    if params[:rating].present?
      @products = @products.joins(:reviews)
                           .group("products.id")
                           .having("AVG(reviews.rating) >= ?", params[:rating].to_i)
    end

    case params[:sort]
    when "price_asc"
      @products = @products.order(price: :asc)
    when "price_desc"
      @products = @products.order(price: :desc)
    when "rating"
      @products = @products.joins(:reviews)
                           .group("products.id")
                           .order(Arel.sql("AVG(reviews.rating) DESC"))
    when "newest"
      @products = @products.order(created_at: :desc)
    end

    @products = @products.page(params[:page]).per(20)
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

    @products = if query.present?
      begin
        Product.search(query, page: params[:page], per_page: 20)
      rescue StandardError
        Product.includes(:category, :reviews)
               .where("title LIKE ?", "%#{Product.sanitize_sql_like(query)}%")
               .page(params[:page]).per(20)
      end
    else
      Product.includes(:category, :reviews).page(params[:page]).per(20)
    end

    render :index
  end

  private

  def set_product
    @product = Product.find(params[:id])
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
