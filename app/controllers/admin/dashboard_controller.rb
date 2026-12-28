module Admin
  class DashboardController < BaseController
    LOW_STOCK = 5
    RECENT_ORDERS = 8

    def show
      @stats = {
        orders_today: Order.where(created_at: Time.current.all_day).count,
        open_orders: Order.where(status: %w[pending confirmed]).count,
        revenue_this_month: Order.where.not(status: "cancelled").where(created_at: Time.current.all_month).sum(:total_amount),
        products: Product.count,
        out_of_stock: Product.where(inventory_count: ..0).count,
        low_stock: Product.where(inventory_count: 1..LOW_STOCK).count,
        customers: customers.count
      }
      @recent_orders = Order.includes(:user).order(created_at: :desc).limit(RECENT_ORDERS)
      @low_stock_products = Product.where(inventory_count: ..LOW_STOCK).order(:inventory_count, :title).limit(8)
    end

    private
      def customers
        User.where.not(id: User.with_role(:admin).select(:id))
      end
  end
end
