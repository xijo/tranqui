require "rails_helper"

RSpec.describe Tag do
  let(:user) { create(:user) }

  it "normalizes names" do
    expect(described_class.normalize("  Lektion   4 ")).to eq("lektion-4")
    expect(user.tags.create!(name: "Lektion 4").name).to eq("lektion-4")
  end

  it "keeps names unique per user" do
    user.tags.create!(name: "lektion-1")
    expect(user.tags.new(name: "Lektion 1")).not_to be_valid
    expect(create(:user).tags.new(name: "Lektion 1")).to be_valid
  end
end
