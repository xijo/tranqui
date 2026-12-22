require "rails_helper"

RSpec.describe RegisterUser do
  let(:params) { { email: "new@example.com", password: "secret123", password_confirmation: "secret123" } }

  it "creates the user and redeems the invitation" do
    invitation = create(:invitation)
    result = described_class.call(params:, invitation:)

    expect(result).to be_success
    expect(result.user).to be_persisted
    expect(invitation.reload.used_by).to eq(result.user)
  end

  it "fails when the invitation was used in the meantime" do
    invitation = create(:invitation)
    Invitation.find(invitation.id).redeem!(invitation.created_by)

    result = described_class.call(params:, invitation:)
    expect(result).to be_failure
    expect(result.user.errors.full_messages).to eq([ "Die Einladung wurde gerade schon benutzt." ])
    expect(User.where(email: "new@example.com")).not_to exist
  end

  it "fails on invalid data and keeps the invitation unused" do
    invitation = create(:invitation)
    result = described_class.call(params: params.merge(password_confirmation: "other"), invitation:)

    expect(result).to be_failure
    expect(result.user.errors).to be_of_kind(:password_confirmation, :confirmation)
    expect(invitation.reload).not_to be_used
  end
end
