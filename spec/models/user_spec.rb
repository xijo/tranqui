require "rails_helper"

RSpec.describe User do
  it "downcases and strips email_address" do
    expect(described_class.new(email_address: " DOWNCASED@EXAMPLE.COM ").email_address).to eq("downcased@example.com")
  end

  it "makes the first user admin, later users not" do
    first = create(:user)
    second = create(:user)
    expect(first).to be_admin
    expect(second).not_to be_admin
  end

  it "requires a password of at least 8 characters" do
    user = described_class.new(email_address: "x@example.com", password: "short")
    expect(user).not_to be_valid
    expect(user.errors).to be_of_kind(:password, :too_short)
  end
end
