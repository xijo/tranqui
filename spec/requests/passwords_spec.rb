require "rails_helper"

RSpec.describe "Passwords" do
  let(:user) { create(:user) }

  def expect_flash(text)
    follow_redirect!
    expect(response.parsed_body.at_css(".alert").text).to match(text)
  end

  it "shows the request form" do
    get new_password_path
    expect(response).to have_http_status(:ok)
  end

  it "sends a reset mail" do
    expect { post passwords_path, params: { email_address: user.email_address } }
      .to have_enqueued_mail(PasswordsMailer, :reset).with(user)
    expect(response).to redirect_to(new_session_path)
    expect_flash(/E-Mail zum Zurücksetzen/)
  end

  it "sends no mail for an unknown address and redirects the same way" do
    expect { post passwords_path, params: { email_address: "missing-user@example.com" } }.not_to have_enqueued_mail
    expect(response).to redirect_to(new_session_path)
    expect_flash(/E-Mail zum Zurücksetzen/)
  end

  it "shows the reset form" do
    get edit_password_path(user.password_reset_token)
    expect(response).to have_http_status(:ok)
  end

  it "rejects an invalid token" do
    get edit_password_path("invalid token")
    expect(response).to redirect_to(new_password_path)
    expect_flash(/Link ist ungültig/)
  end

  it "updates the password" do
    expect { put password_path(user.password_reset_token), params: { password: "new-secret", password_confirmation: "new-secret" } }
      .to change { user.reload.password_digest }
    expect(response).to redirect_to(new_session_path)
    expect_flash(/Passwort geändert/)
  end

  it "rejects non-matching passwords" do
    token = user.password_reset_token
    expect { put password_path(token), params: { password: "no-secret", password_confirmation: "match-secret" } }
      .not_to change { user.reload.password_digest }
    expect(response).to redirect_to(edit_password_path(token))
    expect_flash(/Passwörter sind verschieden/)
  end
end
