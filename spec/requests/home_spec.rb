require "rails_helper"

RSpec.describe "Home" do
  it "redirects to the login when signed out" do
    get root_path
    expect(response).to redirect_to(new_session_path)
  end

  it "shows home when signed in" do
    sign_in_as create(:user)
    get root_path
    expect(response).to have_http_status(:ok)
  end
end
