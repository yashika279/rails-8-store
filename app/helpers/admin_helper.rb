module AdminHelper
  ORDER_STATUS_STYLES = {
    "pending" => "text-bg-warning",
    "confirmed" => "text-bg-info",
    "shipped" => "text-bg-primary",
    "delivered" => "text-bg-success",
    "cancelled" => "text-bg-secondary"
  }.freeze

  # Sidebar link, highlighted on its own page (and below it unless exact).
  def admin_nav_link(label, path, icon:, exact: false)
    active = exact ? current_page?(path) : request.path.start_with?(path)
    link_to path, class: [ "admin-nav-link", { active: active } ], aria: { current: (active ? "page" : nil) } do
      safe_join([ tag.i(class: "bi bi-#{icon}", aria: { hidden: true }), tag.span(label) ])
    end
  end

  def order_status_badge(status)
    tag.span(status.humanize, class: [ "badge", ORDER_STATUS_STYLES.fetch(status, "text-bg-light") ])
  end
end
