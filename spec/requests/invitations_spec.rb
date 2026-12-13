require "rails_helper"

RSpec.describe "Invitations" do
  let!(:admin) { create(:user, :admin) }

  it "lets an admin create and list invitations" do
    sign_in_as admin
    expect { post invitations_path }.to change(admin.invitations, :count).by(1)
    follow_redirect!
    expect(response.body).to include("invitation=#{admin.invitations.last.token}")
  end

  it "lets an admin delete only their own invitations" do
    other_admin = create(:user, :admin)
    invitation = other_admin.invitations.create!
    sign_in_as admin
    delete invitation_path(invitation)
    expect(response).to have_http_status(:not_found)
    expect(invitation.reload).to be_persisted
  end

  it "returns 404 for non-admins" do
    sign_in_as create(:user)
    get invitations_path
    expect(response).to have_http_status(:not_found)
    post invitations_path
    expect(response).to have_http_status(:not_found)
  end

  it "requires authentication" do
    get invitations_path
    expect(response).to redirect_to(new_session_path)
  end
end
