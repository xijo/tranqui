require "rails_helper"

RSpec.describe ApiToken do
  it "shows the plain token once and stores only its digest" do
    api_token = create(:api_token)
    expect(api_token.token).to start_with("tq_")
    expect(api_token.token_digest).to eq(OpenSSL::Digest::SHA256.hexdigest(api_token.token))
    expect(described_class.find(api_token.id).token).to be_nil
  end

  it "authenticates by token and notes the use at most once a minute" do
    api_token = create(:api_token)
    now = Time.zone.parse("2026-12-20 10:00")

    expect(described_class.authenticate(api_token.token, now:)).to eq(api_token)
    expect(api_token.reload.last_used_at).to eq(now)
    described_class.authenticate(api_token.token, now: now + 30.seconds)
    expect(api_token.reload.last_used_at).to eq(now)
    described_class.authenticate(api_token.token, now: now + 2.minutes)
    expect(api_token.reload.last_used_at).to eq(now + 2.minutes)
  end

  it "rejects unknown and blank tokens" do
    create(:api_token)
    expect(described_class.authenticate("tq_unknown")).to be_nil
    expect(described_class.authenticate("")).to be_nil
    expect(described_class.authenticate(nil)).to be_nil
  end

  it "requires a name" do
    expect(build(:api_token, name: " ")).not_to be_valid
  end
end
