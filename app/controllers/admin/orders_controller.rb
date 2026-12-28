module Admin
  class OrdersController < BaseController
    PER_PAGE = 25
    TABS = %w[to_handle shipped delivered cancelled all].freeze

    before_action :set_order, only: %i[ show update status ]

    def index
      @tab = TABS.include?(params[:tab]) ? params[:tab] : "to_handle"
      @counts = Order.group(:status).count
      @orders = search(in_tab(Order.includes(:user, :order_items)))
                  .order(created_at: @tab == "to_handle" ? :asc : :desc) # oldest first when there's work to do
                  .page(params[:page]).per(PER_PAGE)
    end

    def show
    end

    # Private note for staff; customers never see it.
    def update
      if @order.update(params.expect(order: [ :admin_note ]))
        redirect_to admin_order_path(@order), notice: "Note saved."
      else
        render :show, status: :unprocessable_content
      end
    end

    def status
      @order.move_to!(params.require(:status), **params.permit(:carrier, :tracking_number, :cancel_reason).to_h.symbolize_keys)
      redirect_to admin_order_path(@order), notice: "Order ##{@order.id} is now #{@order.status}."
    rescue Order::InvalidTransition, ActiveRecord::RecordInvalid => error
      redirect_to admin_order_path(@order), alert: error.message
    end

    private
      def set_order
        @order = Order.includes(:user, order_items: { product: { photos_attachments: :blob } }).find(params[:id])
      end

      def in_tab(scope)
        case @tab
        when "to_handle" then scope.to_handle
        when "all" then scope
        else scope.where(status: @tab)
        end
      end

      def search(scope)
        query = params[:q].to_s.strip.delete_prefix("#")
        return scope if query.blank?
        return scope.where(id: query) if query.match?(/\A\d{1,9}\z/)

        pattern = "%#{Order.sanitize_sql_like(query)}%"
        scope.left_joins(:user).where(
          "orders.shipping_name ILIKE :p OR orders.shipping_phone ILIKE :p OR users.email_address ILIKE :p OR users.name ILIKE :p",
          p: pattern
        )
      end
  end
end
