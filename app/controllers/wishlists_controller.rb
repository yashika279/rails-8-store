class WishlistsController < ApplicationController
  before_action :require_authentication
  before_action :set_wishlist, only: %i[ destroy move_to_cart ]

  def create
    if params[:product_id].present?
      product = Product.published.find(params[:product_id])
      current_user.wishlists.find_or_create_by!(product: product)
      redirect_to wishlists_path, notice: "Added to your Wish List"
      return
    end

    cart_item = Current.user.cart.cart_items.find(params[:cart_item_id])

    wishlist = current_user.wishlists.find_or_initialize_by(product: cart_item.product)
    wishlist.quantity = cart_item.quantity
    wishlist.save!

    cart_item.destroy

    redirect_to cart_path, notice: "Saved for later"
  end

  def index
    @wishlists = current_user.wishlists.includes(product: :reviews).order(created_at: :desc)
  end

  def destroy
    @wishlist.destroy

    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to wishlists_path }
    end
  end

  def move_to_cart
    ActiveRecord::Base.transaction do
      cart_item = Current.user.cart.cart_items.find_or_initialize_by(
        product: @wishlist.product
      )

      cart_item.quantity ||= 0
      cart_item.quantity += @wishlist.quantity || 1
      cart_item.save!

      @wishlist.destroy!
    end

    redirect_to cart_path, notice: "Item moved to cart"
  end

  private

  def set_wishlist
    @wishlist = current_user.wishlists.find(params[:id])
  end
end
