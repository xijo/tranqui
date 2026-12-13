require "rails_helper"

RSpec.describe "Sign in" do
  it "signs in, opens the settings and signs out" do
    sign_in_as create(:user, email_address: "ana@example.com")
    expect(page).to have_text("Nichts fällig")

    click_on "Einstellungen"
    expect(page).to have_text("Angemeldet als ana@example.com")
    expect(page).to have_css("img[src*='openmoji']", minimum: 1)

    click_on "Abmelden"
    expect(page).to have_button("Anmelden")
  end
end
