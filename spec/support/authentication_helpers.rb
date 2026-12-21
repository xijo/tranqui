module AuthenticationHelpers
  def sign_in_as(user, password: "password")
    post session_path, params: { email: user.email, password: password }
  end

  def sign_out
    delete session_path
  end
end

RSpec.configure do |config|
  config.include AuthenticationHelpers, type: :request
end
