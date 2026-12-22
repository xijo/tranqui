require "rails_helper"

RSpec.describe "Registrations" do
  include ActiveJob::TestHelper

  let!(:admin) { create(:user, :admin) }
  let(:user_params) { { email: "new@example.com", password: "secret123", password_confirmation: "secret123" } }

  it "lets anyone sign up, then waits for approval and tells the admins" do
    get new_registration_path
    expect(response.body).to include("Nach der Anmeldung schaltet ein Admin dein Konto frei.")

    expect { post registration_path, params: { user: user_params } }
      .to change(User, :count).by(1).and have_enqueued_job(NotifyAdminsOfSignUpJob)
    expect(response).to redirect_to(approval_path)
    expect(User.find_by!(email: "new@example.com")).to have_attributes(approved?: false, admin?: false)

    follow_redirect!
    expect(response.body).to include("wartet auf Freischaltung")
    expect(response.parsed_body.at_css("nav")).to be_nil
  end

  it "keeps a waiting account away from everything but the waiting page and sign-out" do
    sign_in_as create(:user, :pending)
    [ root_path, cards_path, settings_path, new_quick_import_path, admin_root_path ].each do |path|
      get path
      expect(response).to redirect_to(approval_path)
    end
    post api_tokens_path, params: { api_token: { name: "Claude" } }
    expect(response).to redirect_to(approval_path)

    delete session_path
    expect(response).to redirect_to(new_session_path)
    expect(cookies[:session_id]).to be_blank
  end

  it "refuses MCP for a waiting account" do
    user = create(:user, :pending)
    token = user.api_tokens.create!(name: "Claude").token
    post mcp_path, params: { jsonrpc: "2.0", id: 1, method: "tools/list" }.to_json,
      headers: McpHelpers::MCP_HEADERS.merge("Authorization" => "Bearer #{token}")
    expect(response).to have_http_status(:unauthorized)
  end

  it "approves an account with an invitation at once, and only once per invitation" do
    invitation = admin.invitations.create!
    get new_registration_path(invitation: invitation.token)
    expect(response.body).to include("Mit deiner Einladung kannst du sofort loslegen.")

    expect { post registration_path, params: { invitation: invitation.token, user: user_params } }.not_to have_enqueued_job
    expect(response).to redirect_to(root_path)
    expect(invitation.reload.used_by).to be_approved

    sign_out
    get new_registration_path(invitation: invitation.token)
    expect(response.body).to include("Nach der Anmeldung schaltet ein Admin dein Konto frei.")
  end

  it "treats an expired invitation like none" do
    invitation = admin.invitations.create!(expires_at: 1.minute.ago)
    post registration_path, params: { invitation: invitation.token, user: user_params }
    expect(response).to redirect_to(approval_path)
  end

  it "makes the first account admin only with a console invitation" do
    User.destroy_all
    post registration_path, params: { user: user_params.merge(email: "stranger@example.com") }
    expect(User.sole).to have_attributes(admin?: false, approved?: false)

    User.destroy_all
    post registration_path, params: { invitation: Invitation.create!.token, user: user_params }
    expect(response).to redirect_to(root_path)
    expect(User.sole).to have_attributes(admin?: true, approved?: true)
  end

  it "re-renders the form on invalid data and keeps the invitation unused" do
    invitation = admin.invitations.create!
    post registration_path, params: { invitation: invitation.token, user: user_params.merge(email: "bad", password_confirmation: "other") }
    expect(response).to have_http_status(:unprocessable_content)
    expect(invitation.reload).not_to be_used
  end
end
