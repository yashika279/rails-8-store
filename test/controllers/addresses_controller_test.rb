require "test_helper"

class AddressesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    post session_path, params: { email_address: @user.email_address, password: "password" }
    @home = addresses(:one) # fixture default
    @office = @user.addresses.create!(full_name: "Test User", phone: "9999999999",
                                      address_line_1: "1 Office Park", city: "Pune",
                                      state: "MH", postal_code: "411001", address_type: "office")
  end

  test "lists addresses with set-as-default for non-default ones" do
    get addresses_url
    assert_response :success
    assert_select ".address-card.is-default", 1
    assert_select "form[action='#{make_default_address_path(@office)}']"
    assert_select "form[action='#{make_default_address_path(@home)}']", 0
  end

  test "set as default moves the default to the chosen address" do
    patch make_default_address_url(@office)

    assert_redirected_to addresses_path
    assert @office.reload.default?
    assert_not @home.reload.default?
    assert_equal 1, @user.addresses.where(default: true).count
  end

  test "set as default from checkout returns to checkout" do
    patch make_default_address_url(@office, return_to: "checkout")
    assert_redirected_to new_order_path
  end

  test "cannot set another user's address as default" do
    patch make_default_address_url(addresses(:two))
    assert_response :not_found
    assert addresses(:two).reload.default?
  end

  test "removing the default address promotes another one" do
    delete address_url(@home)
    assert @office.reload.default?
  end

  test "a user's first address becomes the default" do
    user = users(:two)
    user.addresses.destroy_all
    address = user.addresses.create!(full_name: "Other User", phone: "8888888888",
                                     address_line_1: "456 Side St", city: "Delhi",
                                     state: "DL", postal_code: "110001")
    assert address.default?
  end
end
