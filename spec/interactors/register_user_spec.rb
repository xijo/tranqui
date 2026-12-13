require "rails_helper"

RSpec.describe RegisterUser do
  let(:params) { { email_address: "new@example.com", password: "secret123", password_confirmation: "secret123" } }

  it "creates the user and redeems the invitation" do
    invitation = create(:invitation)
    result = described_class.call(params:, invitation:)

    expect(result).to be_success
    expect(result.user).to be_persisted
    expect(invitation.reload.used_by).to eq(result.user)
  end

  it "works without an invitation" do
    expect(described_class.call(params:, invitation: nil)).to be_success
  end

  it "fails on invalid data and keeps the invitation unused" do
    invitation = create(:invitation)
    result = described_class.call(params: params.merge(password_confirmation: "other"), invitation:)

    expect(result).to be_failure
    expect(result.user.errors).to be_of_kind(:password_confirmation, :confirmation)
    expect(invitation.reload).not_to be_used
  end
end
