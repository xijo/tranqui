module AuthenticationHelpers
  module Request
    def sign_in_as(user, password: "password")
      post session_path, params: { email_address: user.email_address, password: password }
    end

    def sign_out
      delete session_path
    end
  end

  module System
    def sign_in_as(user, password: "password")
      visit new_session_path
      fill_in "E-Mail", with: user.email_address
      fill_in "Passwort", with: password
      click_on "Anmelden"
      expect(page).to have_no_button("Anmelden")
    end
  end
end

RSpec.configure do |config|
  config.include AuthenticationHelpers::Request, type: :request
  config.include AuthenticationHelpers::System, type: :system
end
