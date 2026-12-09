require "test_helper"

class InvitationsControllerTest < ActionDispatch::IntegrationTest
  test "admin creates and lists invitations" do
    sign_in_as users(:one)
    assert_difference -> { users(:one).invitations.count } do
      post invitations_path
    end
    follow_redirect!
    assert_response :success
    assert_match "invitation=#{users(:one).invitations.last.token}", response.body
  end

  test "non-admin gets 404" do
    sign_in_as users(:two)
    get invitations_path
    assert_response :not_found
    post invitations_path
    assert_response :not_found
  end

  test "requires authentication" do
    get invitations_path
    assert_redirected_to new_session_path
  end
end
