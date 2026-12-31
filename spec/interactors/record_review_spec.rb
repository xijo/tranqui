require "rails_helper"

RSpec.describe RecordReview do
  let(:user) { create(:user) }
  let(:items) { 2.times.map { create(:card, user:, es: "palabra #{it}", directions: %w[de_es]).review_items.first } }
  let(:session) { user.study_sessions.create!(mode: "free", queue: items.map(&:id)) }

  it "reviews the current item, logs it with the session and moves on" do
    result = described_class.call(study_session: session, review_item_id: items[0].id.to_s, rating: "3", answer: "palabra", result: "correct")

    expect(result).to be_success
    log = session.review_logs.sole
    expect([ log.review_item, log.rating, log.answer, log.result ]).to eq([ items[0], 3, "palabra", "correct" ])
    expect(items[0].reload.reps).to eq(1)
    expect(session.reload.current_item).to eq(items[1])
  end

  it "records the state after the review" do
    described_class.call(study_session: session, review_item_id: items[0].id, rating: 3)
    log, item = ReviewLog.sole, items[0].reload
    expect([ log.state_after, log.stability_after ]).to eq([ item.state, item.stability ])
    expect(log.state_after).not_to eq(Scheduler::State::NEW)
  end

  it "requeues on Again" do
    described_class.call(study_session: session, review_item_id: items[0].id, rating: 1)
    expect(session.reload.queue).to eq([ items[0].id, items[1].id, items[0].id ])
  end

  it "ignores an item that is not current, e.g. a double submit" do
    result = described_class.call(study_session: session, review_item_id: items[1].id, rating: 3)
    expect(result.error).to eq(:stale)
    expect(session.reload.position).to eq(0)
    expect(ReviewLog.count).to eq(0)
  end

  it "rejects invalid ratings and stores unknown results as nil" do
    expect(described_class.call(study_session: session, review_item_id: items[0].id, rating: "9").error).to eq(:invalid_rating)
    described_class.call(study_session: session, review_item_id: items[0].id, rating: 2, result: "great", answer: "")
    expect([ ReviewLog.last.result, ReviewLog.last.answer ]).to eq([ nil, nil ])
  end
end
