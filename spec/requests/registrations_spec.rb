require "rails_helper"

RSpec.describe "Registrations" do
  let(:admin) { create(:user, :admin) }
  let(:user_params) { { email_address: "new@example.com", password: "secret123", password_confirmation: "secret123" } }

  around { |example| with_env("REGISTRATION_OPEN", nil) { example.run } }

  it "is closed without REGISTRATION_OPEN or invitation" do
    get new_registration_path
    expect(response).to have_http_status(:forbidden)
    expect(response.body).to include("Registrierung geschlossen")

    expect { post registration_path, params: { user: user_params } }.not_to change(User, :count)
    expect(response).to have_http_status(:forbidden)
  end

  it "creates a user and signs in when open" do
    admin
    with_env("REGISTRATION_OPEN", "true") do
      get new_registration_path
      expect(response).to have_http_status(:ok)

      expect { post registration_path, params: { user: user_params } }.to change(User, :count).by(1)
      expect(response).to redirect_to(root_path)
      expect(cookies[:session_id]).to be_present
      expect(User.find_by(email_address: "new@example.com")).not_to be_admin
    end
  end

  it "allows registration once per invitation" do
    invitation = admin.invitations.create!
    get new_registration_path(invitation: invitation.token)
    expect(response).to have_http_status(:ok)

    post registration_path, params: { invitation: invitation.token, user: user_params }
    expect(response).to redirect_to(root_path)
    expect(invitation.reload.used_by.email_address).to eq("new@example.com")

    sign_out
    get new_registration_path(invitation: invitation.token)
    expect(response).to have_http_status(:forbidden)
  end

  it "rejects an expired invitation" do
    invitation = admin.invitations.create!(expires_at: 1.minute.ago)
    get new_registration_path(invitation: invitation.token)
    expect(response).to have_http_status(:forbidden)
  end

  it "re-renders the form on invalid data and keeps the invitation unused" do
    invitation = admin.invitations.create!
    post registration_path, params: { invitation: invitation.token, user: user_params.merge(email_address: "bad", password_confirmation: "other") }
    expect(response).to have_http_status(:unprocessable_entity)
    expect(invitation.reload).not_to be_used
  end
end
