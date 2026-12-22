require "rails_helper"

RSpec.describe "Push subscriptions" do
  let(:user) { create(:user) }
  let(:endpoint) { "https://fcm.googleapis.com/fcm/send/abc" }
  let(:keys) { { p256dh: "BNcRdreALRFXTkOOUHK1EtK2wtaz5Ry4YfYCA_0QTpQ", auth: "tBHItJI5svbpez7KI4CCXg" } }

  def subscribe(time_zone: "America/New_York")
    post push_subscription_path, params: { endpoint:, keys:, time_zone: }, as: :json,
      headers: { "Accept" => "text/vnd.turbo-stream.html" }
  end

  it "stores the device and turns daily reminders on in the browser's time zone" do
    sign_in_as user
    subscribe
    expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    expect(response.body).to include("1 Gerät eingerichtet")
    expect(user.push_subscriptions.sole).to have_attributes(endpoint:, p256dh: keys[:p256dh], auth: keys[:auth])
    expect(user.reload).to have_attributes(reminder_rhythm: "daily", time_zone: "America/New_York")
  end

  it "accepts only endpoints of the browsers' push services" do
    sign_in_as user
    [ "https://evil.example.com/x", "https://fcm.googleapis.com.evil.example.com/x", "http://fcm.googleapis.com/x",
      "https://fcm.googleapis.com:8443/x", "https://169.254.169.254/x" ].each do |bad|
      post push_subscription_path, params: { endpoint: bad, keys: }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
    end
    expect(user.push_subscriptions).to be_empty
    expect(PushSubscription.push_service?("https://wns2-par02p.notify.windows.com/w/?token=x")).to be(true)
  end

  it "keeps the chosen rhythm and ignores unknown time zones" do
    user.update!(reminder_rhythm: "weekdays", reminder_weekdays: [ 5 ])
    sign_in_as user
    subscribe(time_zone: "Mars/Olympus")
    expect(user.reload).to have_attributes(reminder_rhythm: "weekdays", time_zone: "Europe/Berlin")
  end

  it "moves a device to the account that signed in on it" do
    create(:push_subscription, endpoint:)
    sign_in_as user
    subscribe
    expect(PushSubscription.where(endpoint:).sole.user).to eq(user)
  end

  it "removes only the user's own device" do
    other = create(:push_subscription, endpoint:)
    sign_in_as user
    delete push_subscription_path, params: { endpoint: }, as: :json, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    expect(other.reload).to be_persisted

    mine = create(:push_subscription, user:)
    delete push_subscription_path, params: { endpoint: mine.endpoint }, as: :json, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    expect(user.push_subscriptions).to be_empty
  end

  it "turns reminders off from the notification without a session" do
    user.update!(reminder_rhythm: "daily")
    create(:push_subscription, user:, endpoint:)
    post off_push_subscription_path, params: { endpoint: }, as: :json
    expect(response).to have_http_status(:no_content)
    expect(user.reload.reminder_rhythm).to eq("off")

    post off_push_subscription_path, params: { endpoint: "https://fcm.googleapis.com/fcm/send/unknown" }, as: :json
    expect(response).to have_http_status(:no_content)
  end
end
