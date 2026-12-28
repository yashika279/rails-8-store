require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "downcases and strips email_address" do
    user = User.new(email_address: " DOWNCASED@EXAMPLE.COM ")
    assert_equal("downcased@example.com", user.email_address)
  end

  test "customers leaves out store staff" do
    users(:one).add_role(:admin)
    assert_equal [ users(:two) ], User.customers.to_a
  end

  test "blocking signs the user out everywhere; unblocking lets them back" do
    user = users(:two)
    2.times { user.sessions.create! }

    user.block!
    assert user.blocked?
    assert_empty user.sessions.reload

    user.unblock!
    assert_not user.reload.blocked?
  end
end
