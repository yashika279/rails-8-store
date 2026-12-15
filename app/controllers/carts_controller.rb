class CartsController < ApplicationController
  def show
    @cart = Current.user.cart
    @saved_items = Current.user.wishlists.includes(:product).order(created_at: :desc)
  end
end
