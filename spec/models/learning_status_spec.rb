require "rails_helper"

RSpec.describe LearningStatus do
  let(:user) { create(:user) }

  it "counts cards as new, learning or secure, without suspended ones" do
    fresh = create(:card, user:, es: "el sol")
    learning = create(:card, user:, es: "la luna")
    half = create(:card, user:, es: "el mar")
    secure = create(:card, user:, es: "la casa")
    create(:card, user:, es: "el río", suspended: true)

    learning.review_items.first.update!(state: Scheduler::State::LEARNING)
    half.review_items.first.update!(state: Scheduler::State::REVIEW, stability: 40)
    secure.review_items.update_all(state: Scheduler::State::REVIEW, stability: LearningStatus::SECURE_DAYS)

    status = described_class.new(user.review_items.active)
    expect([ status.new, status.learning, status.secure, status.total ]).to eq([ 1, 2, 1, 4 ])
    expect(status).to be_unfinished
    expect(status.percent(:learning)).to eq(50.0)
    expect(fresh.review_items).to all(be_new)
  end

  it "is empty without cards" do
    status = described_class.new(user.review_items)
    expect([ status.total, status.percent(:new), status.unfinished? ]).to eq([ 0, 0, false ])
  end
end
