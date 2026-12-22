require "rails_helper"

RSpec.describe SendReminder do
  let(:user) { create(:user, reminder_rhythm: "daily") }
  let!(:phone) { create(:push_subscription, user:) }
  let!(:laptop) { create(:push_subscription, user:) }

  it "sends the fixed text to every device and remembers when" do
    allow(WebPush).to receive(:payload_send)
    freeze_time do
      expect(described_class.call(user:).sent).to eq(2)
      expect(user.reload.last_reminded_at).to eq(Time.current)
    end
    expect(WebPush).to have_received(:payload_send).with(hash_including(endpoint: phone.endpoint,
      message: { title: "Tranqui", body: "Lust auf ein paar Karten?", url: "/", kind: "reminder" }.to_json)).once
  end

  it "drops subscriptions the push service no longer knows" do
    gone = instance_double(Net::HTTPGone, body: "", inspect: "410")
    allow(WebPush).to receive(:payload_send) do |endpoint:, **|
      raise WebPush::ExpiredSubscription.new(gone, "push.example.com") if endpoint == laptop.endpoint
    end
    expect(described_class.call(user:).sent).to eq(1)
    expect(user.push_subscriptions.reload).to eq([ phone ])
  end
end
