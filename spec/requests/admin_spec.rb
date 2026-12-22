require "rails_helper"

RSpec.describe "Admin" do
  let!(:admin) { create(:user, :admin) }
  let(:user) { create(:user, email: "anna@example.com") }

  it "is invisible to non-admins" do
    sign_in_as user
    get admin_root_path
    expect(response).to have_http_status(:not_found)
    post admin_invitations_path, params: { invitation: { note: "x" } }
    expect(response).to have_http_status(:not_found)
    post admin_user_block_path(admin)
    expect(response).to have_http_status(:not_found)
    expect(admin.reload).not_to be_blocked
  end

  it "lists accounts with card counts and last practice" do
    create(:card, user:).review_items.first.review_logs.create!(rating: 3, reviewed_at: Time.zone.local(2026, 12, 20, 9))
    sign_in_as admin
    get admin_root_path
    row = response.parsed_body.at_css("#user_#{user.id}")
    expect(row.text).to include("anna@example.com", "1 Karten", "zuletzt geübt 20.12.2026")
    expect(response.parsed_body.at_css("#user_#{admin.id} form")).to be_nil
  end

  it "creates invitations with a note and deletes open ones" do
    sign_in_as admin
    post admin_invitations_path, params: { invitation: { note: " Anna " } }
    invitation = Invitation.sole
    expect(invitation).to have_attributes(note: "Anna", created_by: admin)

    follow_redirect!
    expect(response.body).to include("invitation=#{invitation.token}")

    delete admin_invitation_path(invitation)
    expect(Invitation.count).to eq(0)
  end

  it "blocks a user everywhere and unblocks them" do
    user_session = user.sessions.create!
    token = user.api_tokens.create!(name: "Claude").token
    create(:push_subscription, user:)
    user.invitations.create!
    card = create(:card, user:)

    sign_in_as admin
    post admin_user_block_path(user)
    expect(flash[:notice]).to eq("anna@example.com ist gesperrt.")
    expect(user.reload).to be_blocked
    expect([ user.sessions, user.api_tokens, user.push_subscriptions, user.invitations ].map(&:count)).to eq([ 0, 0, 0, 0 ])
    expect(Session.exists?(user_session.id)).to be(false)
    expect(card.reload).to be_persisted
    expect(ApiToken.authenticate(token)).to be_nil

    delete admin_user_block_path(user)
    expect(user.reload).not_to be_blocked
  end

  it "approves or rejects accounts waiting after sign-up" do
    waiting = create(:user, :pending, email: "neu@example.com")
    rejected = create(:user, :pending, email: "spam@example.com")
    sign_in_as admin

    get settings_path
    expect(response.parsed_body.at_css("nav .indicator-item").text).to eq("2")
    get admin_root_path
    expect(response.parsed_body.css("#pending_users li").map { it.at_css("p").text }).to eq(%w[neu@example.com spam@example.com])

    post admin_user_approval_path(waiting)
    expect(waiting.reload).to be_approved
    delete admin_user_approval_path(rejected)
    expect(User.exists?(rejected.id)).to be(false)

    delete admin_user_approval_path(admin)
    expect(response).to have_http_status(:not_found)
    expect(admin.reload).to be_persisted
  end

  it "refuses to block the admin's own account" do
    sign_in_as admin
    post admin_user_block_path(admin)
    expect(flash[:alert]).to eq("Du kannst dich nicht selbst sperren.")
    expect(admin.reload).not_to be_blocked
  end

  it "keeps blocked users out of sign-in, sessions and MCP" do
    user.update!(blocked_at: Time.current)
    post session_path, params: { email: user.email, password: "password" }
    expect(flash[:alert]).to eq("Dieses Konto ist gesperrt.")
    expect(cookies[:session_id]).to be_blank

    user.update!(blocked_at: nil)
    sign_in_as user
    user.update!(blocked_at: Time.current)
    get root_path
    expect(response).to redirect_to(new_session_path)

    token = user.api_tokens.create!(name: "Claude").token
    post mcp_path, params: { jsonrpc: "2.0", id: 1, method: "tools/list" }.to_json,
      headers: McpHelpers::MCP_HEADERS.merge("Authorization" => "Bearer #{token}")
    expect(response).to have_http_status(:unauthorized)
  end
end
