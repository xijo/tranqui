require "rails_helper"

RSpec.describe StartStudySession do
  let(:user) { create(:user) }

  before { create(:card, user:) }

  it "creates a session with the queue and the filter" do
    result = described_class.call(user:, filter: PracticeFilter.new(mode: "new", directions: %w[de_es]))
    expect(result).to be_success
    session = result.study_session
    expect(session.mode).to eq("new")
    expect(session.queue).to eq(user.cards.first.review_items.where(direction: "de_es").ids)
    expect(session.filter).to include("directions" => %w[de_es], "limit" => 20)
  end

  it "remembers the filter only when asked" do
    filter = PracticeFilter.new(mode: "weak", limit: 50)
    expect { described_class.call(user:, filter:) }.not_to change { user.reload.practice_preferences }
    user.review_items.first.review!(1)
    described_class.call(user:, filter:, remember: true)
    expect(user.reload.practice_filter.to_h).to eq(filter.to_h)
  end

  it "fails when nothing matches" do
    result = described_class.call(user:, filter: PracticeFilter.new(mode: "weak"))
    expect(result).to be_failure
    expect(result.error).to eq("Keine passenden Karten.")
    expect(user.study_sessions).to be_empty
  end

  it "fails on an invalid filter" do
    result = described_class.call(user:, filter: PracticeFilter.new(directions: []))
    expect(result.error).to eq("Wähl mindestens eine Richtung.")
  end
end
