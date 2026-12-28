require "test_helper"

class Admin::ProductsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:one)
    @admin.add_role(:admin)
    @customer = users(:two)
    @product = products(:one) # in a past order
    @category = categories(:one)
  end

  def photo(name = "photo.png", type = "image/png")
    fixture_file_upload(name, type)
  end

  def product_attributes(**overrides)
    { title: "Chew Toy", price: "249", inventory_count: "12", category_id: @category.id, published: "1" }.merge(overrides)
  end

  test "customers can't get in" do
    sign_in_as @customer
    get admin_products_path
    assert_redirected_to root_path
  end

  test "lists products, hidden ones too" do
    products(:two).update!(published: false)
    sign_in_as @admin
    get admin_products_path

    assert_response :success
    assert_select "title", /Products · Admin/
    assert_select "##{dom_id(@product)}", text: /Basic Tee/
    assert_select "##{dom_id(products(:two))}", text: /Hidden/
  end

  test "filters by search text, stock and status" do
    products(:two).update!(published: false, inventory_count: 0)
    sign_in_as @admin

    get admin_products_path(q: "tee-001")
    assert_select "##{dom_id(@product)}"
    assert_select "##{dom_id(products(:two))}", count: 0

    get admin_products_path(stock: "out")
    assert_select "##{dom_id(products(:two))}"
    assert_select "##{dom_id(@product)}", count: 0

    get admin_products_path(status: "published")
    assert_select "##{dom_id(@product)}"
    assert_select "##{dom_id(products(:two))}", count: 0
  end

  test "an empty store invites the first product" do
    OrderItem.delete_all
    Product.destroy_all
    sign_in_as @admin
    get admin_products_path

    assert_select "a[href=?]", new_admin_product_path, text: "Add your first product"
  end

  test "adds a product with photos" do
    sign_in_as @admin

    assert_difference "Product.count" do
      post admin_products_path, params: { product: product_attributes(photos: [ photo, photo ]) }
    end
    product = Product.last
    assert_redirected_to edit_admin_product_path(product)
    assert_equal 2, product.photos.count
    assert_equal product.photos.first, product.cover_image
    assert product.published?
  end

  test "creates the category typed in the form" do
    sign_in_as @admin

    assert_difference [ "Product.count", "Category.count" ] do
      post admin_products_path, params: { product: product_attributes(category_id: ""), new_category_name: "  Dog   food " }
    end
    assert_equal "Dog food", Product.last.category.name
  end

  test "shows errors and keeps the form when the product is invalid" do
    sign_in_as @admin

    assert_no_difference "Product.count" do
      post admin_products_path, params: { product: product_attributes(title: "", photos: [ photo("notes.txt", "text/plain") ]) }
    end
    assert_response :unprocessable_content
    assert_select ".alert-danger", text: /Title can't be blank/
    assert_select ".alert-danger", text: /must be JPEG, PNG or WebP/
  end

  test "saving adds new photos and removes the ticked ones" do
    @product.photos.attach(photo)
    old = @product.photos.first
    sign_in_as @admin

    patch admin_product_path(@product), params: { product: { title: "Basic Tee v2", photos: [ "", photo ] } }
    assert_equal 2, @product.reload.photos.count
    assert_equal "Basic Tee v2", @product.title

    patch admin_product_path(@product), params: { product: { title: "Basic Tee v2" }, remove_photo_ids: [ old.id ] }
    assert_equal 1, @product.reload.photos.count
    assert_not_includes @product.photos.map(&:id), old.id
  end

  test "hide and show from the list" do
    sign_in_as @admin

    patch admin_product_path(@product, product: { published: false }), headers: { "HTTP_REFERER" => admin_products_url }
    assert_redirected_to admin_products_url
    assert_not @product.reload.published?

    patch admin_product_path(@product, product: { published: true })
    assert @product.reload.published?
  end

  test "a product in past orders can't be deleted" do
    sign_in_as @admin

    assert_no_difference "Product.count" do
      delete admin_product_path(@product)
    end
    assert_redirected_to edit_admin_product_path(@product)
    assert_match "Hide it from the shop instead", flash[:alert]
  end

  test "deletes a product nobody has ordered, even if it's in a wish list" do
    product = Product.create!(product_attributes.except(:category_id, :published).merge(category: @category))
    Wishlist.create!(user: @customer, product: product)
    sign_in_as @admin

    assert_difference "Product.count", -1 do
      delete admin_product_path(product)
    end
    assert_redirected_to admin_products_path
  end
end
