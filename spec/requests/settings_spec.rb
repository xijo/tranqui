require "rails_helper"

RSpec.describe "Settings" do
  let!(:admin) { create(:user) }
  let(:user) { create(:user) }

  before { sign_in_as user }

  it "turns reading answers aloud on and off" do
    get settings_path
    expect(response.parsed_body.at_css("input[type=checkbox][name='user[speak_answers]']")["checked"]).to be_nil

    patch settings_path, params: { user: { speak_answers: "1" } }
    expect(response).to redirect_to(settings_path)
    expect(user.reload.speak_answers).to be(true)

    patch settings_path, params: { user: { speak_answers: "0", admin: "1" } }
    expect(user.reload).to have_attributes(speak_answers: false, admin: false)
  end
end
