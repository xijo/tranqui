require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "downcases and strips email_address" do
    user = User.new(email_address: " DOWNCASED@EXAMPLE.COM ")
    assert_equal("downcased@example.com", user.email_address)
  end

  test "first user becomes admin, later users do not" do
    User.delete_all
    first = User.create!(email_address: "first@example.com", password: "secret123")
    second = User.create!(email_address: "second@example.com", password: "secret123")
    assert first.admin?
    assert_not second.admin?
  end

  test "requires a password of at least 8 characters" do
    user = User.new(email_address: "x@example.com", password: "short")
    assert_not user.valid?
    assert user.errors.of_kind?(:password, :too_short)
  end
end
