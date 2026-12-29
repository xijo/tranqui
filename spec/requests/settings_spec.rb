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

  it "overrides the device's light or dark mode" do
    get settings_path
    html = response.parsed_body
    expect(html.at_css("html")["data-theme"]).to be_nil
    expect(html.at_css("input[type=radio][name='user[color_scheme]'][value=system]")["checked"]).to eq("checked")
    expect(html.css("meta[name=theme-color]").map { it["media"] }).to eq([ "(prefers-color-scheme: light)", "(prefers-color-scheme: dark)" ])

    patch settings_path, params: { user: { color_scheme: "dark" } }
    expect(user.reload.color_scheme).to eq("dark")

    get root_path
    html = response.parsed_body
    expect(html.at_css("html")["data-theme"]).to eq("tranqui-dark")
    expect(html.css("meta[name=theme-color]").map { it["media"] }).to eq([ "not all", "all" ])

    patch settings_path, params: { user: { color_scheme: "light" } }
    get root_path
    expect(response.parsed_body.at_css("html")["data-theme"]).to eq("tranqui")

    patch settings_path, params: { user: { color_scheme: "purple" } }
    expect(user.reload.color_scheme).to eq("light")
  end

  it "keeps the device's mode for signed-out visitors" do
    user.update!(color_scheme: "dark")
    delete session_path
    get new_session_path
    expect(response.parsed_body.at_css("html")["data-theme"]).to be_nil
  end

  it "hides the reminder rhythm until a device is set up" do
    get settings_path
    expect(response.body).to include("Auf diesem Gerät einschalten")
    expect(response.parsed_body.at_css("select[name='user[reminder_rhythm]']")).to be_nil
  end

  it "changes the reminder rhythm in place" do
    create(:push_subscription, user:)
    turbo = { "Accept" => "text/vnd.turbo-stream.html" }

    patch settings_path, params: { user: { reminder_rhythm: "weekdays" } }, headers: turbo
    expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    expect(user.reload).to have_attributes(reminder_rhythm: "weekdays", reminder_weekdays: [ 1 ])
    expect(Nokogiri::HTML5.fragment(response.body).css("input[name='user[reminder_weekdays][]'][checked]").map { it["value"] }).to eq(%w[1])

    patch settings_path, params: { user: { reminder_weekdays: [ "", "2", "6" ], reminder_time: "07:30" } }, headers: turbo
    expect(user.reload).to have_attributes(reminder_weekdays: [ 2, 6 ], reminder_time: "07:30")

    patch settings_path, params: { user: { reminder_weekdays: [ "" ] } }, headers: turbo
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("braucht mindestens einen Tag")
    expect(user.reload.reminder_weekdays).to eq([ 2, 6 ])
  end
end
