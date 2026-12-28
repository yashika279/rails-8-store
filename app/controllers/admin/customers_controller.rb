module Admin
  class CustomersController < BaseController
    PER_PAGE = 25
    SORTS = {
      "newest" => "users.created_at DESC",
      "spent" => "total_spent DESC, users.created_at DESC",
      "orders" => "orders_count DESC, users.created_at DESC",
      "recent" => "last_order_at DESC NULLS LAST, users.created_at DESC"
    }.freeze

    before_action :set_customer, only: %i[ show update block unblock password_reset ]

    def index
      @sort = SORTS.key?(params[:sort]) ? params[:sort] : "newest"
      @customers = filtered(with_order_totals(User.customers))
                     .order(Arel.sql(SORTS.fetch(@sort)))
                     .page(params[:page]).per(PER_PAGE)
    end

    def show
      @orders = @customer.orders.includes(:order_items).order(created_at: :desc)
      @counted_orders = @orders.reject(&:cancelled?)
      @last_seen_at = @customer.sessions.maximum(:updated_at)
    end

    # Staff note; the customer never sees it.
    def update
      @customer.update!(params.expect(user: [ :admin_note ]))
      redirect_to admin_customer_path(@customer), notice: "Note saved."
    end

    def block
      @customer.block!
      redirect_to admin_customer_path(@customer), notice: "#{display_name} is blocked and has been signed out."
    end

    def unblock
      @customer.unblock!
      redirect_to admin_customer_path(@customer), notice: "#{display_name} can sign in again."
    end

    def password_reset
      PasswordsMailer.reset(@customer).deliver_later
      redirect_to admin_customer_path(@customer), notice: "Password reset email sent to #{@customer.email_address}."
    end

    private
      # Staff accounts are managed separately, so only customers are found here.
      def set_customer
        @customer = User.customers.find(params[:id])
      end

      def display_name
        @customer.name.presence || @customer.email_address
      end

      # Each customer with their order count, spend (cancelled orders left out) and last order date.
      def with_order_totals(scope)
        scope.left_joins(:orders).group("users.id").select(
          "users.*",
          "COUNT(orders.id) AS orders_count",
          "COALESCE(SUM(orders.total_amount) FILTER (WHERE orders.status <> 'cancelled'), 0) AS total_spent",
          "MAX(orders.created_at) AS last_order_at"
        )
      end

      def filtered(scope)
        if (query = params[:q].to_s.strip).present?
          pattern = "%#{User.sanitize_sql_like(query)}%"
          scope = scope.where("users.name ILIKE :p OR users.email_address ILIKE :p OR users.phone ILIKE :p", p: pattern)
        end
        case params[:filter]
        when "buyers" then scope = scope.having("COUNT(orders.id) > 0")
        when "no_orders" then scope = scope.having("COUNT(orders.id) = 0")
        when "blocked" then scope = scope.merge(User.blocked)
        end
        scope
      end
  end
end
