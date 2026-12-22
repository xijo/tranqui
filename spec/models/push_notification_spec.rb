require "rails_helper"

RSpec.describe PushNotification do
  it "tells active admins about a sign-up, without the reminder switch" do
    admin = create(:user, :admin)
    device = create(:push_subscription, user: admin)
    create(:push_subscription, user: create(:user, :admin, blocked_at: Time.current))
    allow(WebPush).to receive(:payload_send)

    NotifyAdminsOfSignUpJob.perform_now
    expect(WebPush).to have_received(:payload_send).once.with(hash_including(endpoint: device.endpoint,
      message: { title: "Tranqui", body: "Neue Anmeldung wartet auf Freischaltung.", url: "/admin", kind: "admin" }.to_json))
  end
end
