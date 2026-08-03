module Authorization
  extend ActiveSupport::Concern

  class_methods do
    def require_admin(**options)
      before_action :require_admin, **options
    end
  end

  private

  def require_admin
    return if current_user&.has_role?(:admin)

    redirect_to root_path, alert: "You are not authorized to perform this action."
  end
end
