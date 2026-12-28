module ProductsHelper
  SORT_OPTIONS = [
    [ "Featured", "" ],
    [ "Price: Low to High", "price_asc" ],
    [ "Price: High to Low", "price_desc" ],
    [ "Avg. Customer Review", "rating" ],
    [ "Biggest Discount", "discount" ],
    [ "Newest Arrivals", "newest" ]
  ].freeze

  PRICE_RANGES = [
    [ "Under ₹50", nil, 50 ],
    [ "₹50 – ₹200", 50, 200 ],
    [ "₹200 – ₹1,000", 200, 1000 ],
    [ "Over ₹1,000", 1000, nil ]
  ].freeze

  # Current listing filters (only the ones we know about), as a plain hash.
  def current_filters
    request.query_parameters.slice(*ProductsController::FILTER_PARAMS).compact_blank
  end

  # URL for the current listing (index or search) with some filters changed.
  # Pass nil to drop a filter.
  def listing_url(changes = {})
    params_hash = current_filters.merge(changes.stringify_keys).compact_blank
    path = params_hash["query"].present? ? search_path : products_path
    "#{path}#{"?#{params_hash.to_query}" if params_hash.any?}"
  end

  def filters_active?
    current_filters.except("query", "sort").any?
  end

  # A src for an image that is either an uploaded photo or a URL string.
  def product_image_src(image)
    image.is_a?(String) ? image : rails_blob_path(image, only_path: true)
  end

  def next_page_url(products)
    url_for(current_filters.merge(page: products.next_page, format: :turbo_stream, only_path: true))
  end
end
