class OrdersController < ApplicationController
  before_action :require_authentication

  def index
    @orders = Current.user.orders.includes(order_items: :product).order(created_at: :desc)
  end

  def new
    @cart = Current.user.cart
    @addresses = Current.user.addresses
    @default_address = @addresses.find_by(default: true) || @addresses.first

    if @cart.blank? || @cart.cart_items.empty?
      redirect_to cart_path, alert: "Your cart is empty."
      return
    end
    return if checkout_blocked?(@cart)

    redirect_to new_address_path, alert: "Please add a delivery address first." if @addresses.empty?
  end

  def create
    cart = Current.user.cart
    if cart.blank? || cart.cart_items.empty?
      redirect_to cart_path, alert: "Your cart is empty."
      return
    end

    return if checkout_blocked?(cart)

    address = current_user.addresses.find_by(id: params[:address_id])

    unless address
      redirect_to new_order_path, alert: "Please select a delivery address."
      return
    end

    order = place_order!(cart, address)
    redirect_to order_path(order), notice: "Order placed successfully. Pay cash on delivery."
  rescue StockUnavailable => e
    redirect_to cart_path, alert: e.message
  rescue ActiveRecord::RecordInvalid => e
    redirect_to new_order_path, alert: e.record.errors.full_messages.to_sentence
  end

  def show
    @order = Current.user.orders.includes(order_items: :product).find(params[:id])
  end

  private

  class StockUnavailable < StandardError; end

  # Store paused or below the minimum order: back to the cart with the reason.
  def checkout_blocked?(cart)
    problem = StoreSetting.current.checkout_problem(cart.total_amount)
    redirect_to cart_path, alert: problem if problem
    problem.present?
  end

  def place_order!(cart, address)
    order = nil

    ActiveRecord::Base.transaction do
      order = current_user.orders.create!(
        total_amount: cart.grand_total,
        delivery_fee: cart.delivery_fee,
        status: :confirmed,
        payment_method: "cod",
        shipping_name: address.full_name,
        shipping_phone: address.phone,
        shipping_address_line_1: address.address_line_1,
        shipping_address_line_2: address.address_line_2,
        shipping_city: address.city,
        shipping_state: address.state,
        shipping_postal_code: address.postal_code
      )

      cart.cart_items.includes(:product).each do |cart_item|
        product = Product.lock.find(cart_item.product_id)

        if cart_item.quantity > product.inventory_count
          raise StockUnavailable, "#{product.title} only has #{product.inventory_count} in stock."
        end

        order.order_items.create!(
          product: product,
          quantity: cart_item.quantity,
          price: product.discounted_price
        )

        product.update!(inventory_count: product.inventory_count - cart_item.quantity)
      end

      cart.cart_items.destroy_all
    end

    order
  end
end
