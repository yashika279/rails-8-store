module ApplicationHelper
  # The current tenant's store name (mailers run outside a request, so they
  # may have no tenant yet).
  def store_name
    Current.tenant&.name || "our store"
  end

  # ₹1,299.00 style price.
  def inr(amount)
    number_to_currency(amount.to_d, unit: "₹", precision: 2, format: "%u%n")
  end

  # Amazon-style big price: ₹ as superscript, whole part large, paise as superscript.
  def price_tag(amount, size: :md)
    rupees, paise = format("%.2f", amount.to_d).split(".")
    tag.span(class: "price price-#{size}") do
      safe_join([
        tag.span("₹", class: "price-symbol"),
        tag.span(number_with_delimiter(rupees.to_i), class: "price-whole"),
        tag.span(paise, class: "price-fraction")
      ])
    end
  end

  # Full / half / empty stars using bootstrap-icons.
  def star_rating(rating, css: nil)
    rating = rating.to_f
    stars = 5.times.map do |i|
      icon = if rating >= i + 0.75 then "bi-star-fill"
      elsif rating >= i + 0.25 then "bi-star-half"
      else "bi-star"
      end
      tag.i(class: "bi #{icon}")
    end
    tag.span(safe_join(stars), class: [ "stars", css ], title: "#{rating} out of 5 stars",
                                aria: { label: "#{rating} out of 5 stars" })
  end

  def store_settings
    StoreSetting.current
  end

  # "Get it by" date from the store's delivery time (today, or from an order's date).
  def estimated_delivery_date(from = Date.current)
    store_settings.estimated_delivery_date(from).strftime("%A, %-d %B")
  end

  # "FREE delivery" / "FREE delivery over ₹499" / "Delivery ₹40", for product pages.
  def delivery_promise
    settings = store_settings
    if settings.always_free_delivery?
      "FREE delivery"
    elsif settings.free_delivery_threshold
      "FREE delivery over #{inr(settings.free_delivery_threshold)}"
    else
      "Delivery #{inr(settings.delivery_fee)}"
    end
  end

  def delivery_fee_label(fee)
    fee.to_d.zero? ? "FREE" : inr(fee)
  end

  def nav_cart_count
    return 0 unless authenticated? && Current.user.cart

    Current.user.cart.cart_items.sum(:quantity)
  end

  def flash_class(type)
    case type.to_s
    when "notice" then "success"
    when "alert" then "danger"
    else "info"
    end
  end
end
