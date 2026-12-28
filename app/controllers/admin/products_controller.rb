module Admin
  class ProductsController < BaseController
    PER_PAGE = 25
    STOCK_FILTERS = {
      "in" => 6..,
      "low" => 1..5,
      "out" => ..0
    }.freeze

    before_action :set_product, only: %i[ edit update destroy ]

    def index
      @categories = Category.order(:name)
      @products = filtered(Product.includes(:category).with_attached_photos)
                    .order(updated_at: :desc)
                    .page(params[:page]).per(PER_PAGE)
    end

    def new
      @product = Product.new(published: true)
    end

    def create
      @product = Product.new(product_params)
      @product.photos = uploaded_photos
      assign_new_category

      if @product.save
        redirect_to edit_admin_product_path(@product), notice: "#{@product.title} was added."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      @product.assign_attributes(product_params)
      update_photos if params[:product].key?(:photos) || params[:remove_photo_ids].present?
      assign_new_category

      if @product.save
        redirect_back_or_to edit_admin_product_path(@product), notice: "#{@product.title} was saved."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      if @product.order_items.exists?
        redirect_to edit_admin_product_path(@product),
                    alert: "#{@product.title} is in past orders, so it can't be deleted. Hide it from the shop instead."
      else
        @product.destroy!
        redirect_to admin_products_path, notice: "#{@product.title} was deleted.", status: :see_other
      end
    end

    private
      def set_product
        @product = Product.find(params[:id])
      end

      def product_params
        params.expect(product: [
          :title, :description, :category_id, :price, :discount_percentage, :inventory_count,
          :sku, :brand, :availability_status, :thumbnail, :published
        ])
      end

      def filtered(scope)
        if (query = params[:q].to_s.strip).present?
          pattern = "%#{Product.sanitize_sql_like(query)}%"
          scope = scope.where("products.title ILIKE :p OR products.sku ILIKE :p OR products.brand ILIKE :p", p: pattern)
        end
        scope = scope.where(category_id: params[:category_id]) if params[:category_id].present?
        scope = scope.where(inventory_count: STOCK_FILTERS[params[:stock]]) if STOCK_FILTERS.key?(params[:stock])
        case params[:status]
        when "published" then scope = scope.where(published: true)
        when "hidden" then scope = scope.where(published: false)
        end
        scope
      end

      def uploaded_photos
        Array(params.dig(:product, :photos)).select { it.respond_to?(:content_type) }
      end

      # Keep current photos except the ones ticked for removal, then add new uploads.
      def update_photos
        remove_ids = Array(params[:remove_photo_ids]).map(&:to_i)
        kept = @product.photos.reject { remove_ids.include?(it.id) }.map(&:blob)
        @product.photos = kept + uploaded_photos
      end

      # A new store has no categories, so the form can create one.
      def assign_new_category
        name = params[:new_category_name].to_s.squish
        @product.category = Category.find_or_create_by!(name: name) if name.present?
      end
  end
end
