class CartItemsController < ApplicationController
  before_action :require_authentication
  before_action :set_cart_item, only: %i[ update destroy ]

  def create
    cart = Current.user.cart || Current.user.create_cart
    product = Product.published.find(params[:product_id])

    if product.inventory_count.to_i <= 0
      redirect_back fallback_location: products_path, alert: "This product is out of stock."
      return
    end

    quantity = params.fetch(:quantity, 1).to_i.clamp(1, 100)

    cart_item = cart.cart_items.find_or_initialize_by(product: product)
    cart_item.quantity ||= 0
    cart_item.quantity += quantity

    if cart_item.quantity > product.inventory_count
      redirect_back fallback_location: products_path,
                    alert: "Only #{product.inventory_count} available in stock."
      return
    end

    if cart_item.save
      if params[:buy_now].present?
        redirect_to new_order_path
      else
        @product = product
        flash.now[:notice] = "Added to cart: #{product.title}"
        respond_to do |format|
          format.turbo_stream
          format.html { redirect_to cart_path, notice: "Product added to cart" }
        end
      end
    else
      redirect_back fallback_location: products_path, alert: "Unable to add product"
    end
  end

  def destroy
    @cart = @cart_item.cart
    @cart_item.destroy

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to cart_path }
    end
  end

  def update
    quantity = params.require(:cart_item).permit(:quantity)[:quantity].to_i
    product = @cart_item.product

    if quantity > product.inventory_count
      respond_to do |format|
        format.turbo_stream do
          flash.now[:alert] = "Only #{product.inventory_count} available in stock."
          @cart = @cart_item.cart
          render :update, status: :unprocessable_entity
        end
        format.html do
          redirect_to cart_path, alert: "Only #{product.inventory_count} available in stock."
        end
      end
      return
    end

    @cart_item.update!(quantity: quantity)
    @cart = @cart_item.cart

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to cart_path }
    end
  end

  private

  def set_cart_item
    @cart_item = Current.user.cart.cart_items.find(params[:id])
  end
end
