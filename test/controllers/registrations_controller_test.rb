require "test_helper"

class RegistrationsControllerTest < ActionDispatch::IntegrationTest
  setup { @admin = users(:one) }

  test "registration is closed without REGISTRATION_OPEN or invitation" do
    with_registration_open(nil) do
      get new_registration_path
      assert_response :forbidden
      assert_match "Registrierung geschlossen", response.body

      assert_no_difference -> { User.count } do
        post registration_path, params: { user: { email_address: "new@example.com", password: "secret123", password_confirmation: "secret123" } }
      end
      assert_response :forbidden
    end
  end

  test "open registration creates a user and signs in" do
    with_registration_open("true") do
      get new_registration_path
      assert_response :success

      assert_difference -> { User.count } do
        post registration_path, params: { user: { email_address: "new@example.com", password: "secret123", password_confirmation: "secret123" } }
      end
      assert_redirected_to root_path
      assert cookies[:session_id].present?
      assert_not User.find_by(email_address: "new@example.com").admin?
    end
  end

  test "invitation allows registration once" do
    invitation = @admin.invitations.create!
    with_registration_open(nil) do
      get new_registration_path(invitation: invitation.token)
      assert_response :success

      post registration_path, params: { invitation: invitation.token, user: { email_address: "invited@example.com", password: "secret123", password_confirmation: "secret123" } }
      assert_redirected_to root_path
      invitation.reload
      assert invitation.used?
      assert_equal "invited@example.com", invitation.used_by.email_address

      sign_out
      get new_registration_path(invitation: invitation.token)
      assert_response :forbidden
    end
  end

  test "expired invitation is rejected" do
    invitation = @admin.invitations.create!(expires_at: 1.minute.ago)
    with_registration_open(nil) do
      get new_registration_path(invitation: invitation.token)
      assert_response :forbidden
    end
  end

  test "invalid data re-renders the form and keeps the invitation unused" do
    invitation = @admin.invitations.create!
    post registration_path, params: { invitation: invitation.token, user: { email_address: "bad", password: "secret123", password_confirmation: "other" } }
    assert_response :unprocessable_entity
    assert_not invitation.reload.used?
  end

  private
    def with_registration_open(value)
      previous = ENV["REGISTRATION_OPEN"]
      ENV["REGISTRATION_OPEN"] = value
      yield
    ensure
      ENV["REGISTRATION_OPEN"] = previous
    end
end
