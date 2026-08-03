# Searchkick talks to OpenSearch when OPENSEARCH_URL is set.
# Without it, Product.search falls back to SQL in ProductsController#search.
if ENV["OPENSEARCH_URL"].present?
  Searchkick.client = OpenSearch::Client.new(url: ENV["OPENSEARCH_URL"])
end
