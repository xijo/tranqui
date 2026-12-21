require "rails_helper"

RSpec.describe StudySession do
  let(:user) { create(:user) }
  let(:items) { 6.times.map { create(:card, user:, es: "palabra #{it}", directions: %w[de_es]).review_items.first } }
  let(:session) { user.study_sessions.create!(mode: "free", queue: items.map(&:id)) }

  it "starts with the first item" do
    expect(session.current_item).to eq(items[0])
    expect(session.progress).to eq(0)
  end

  it "requeues an item 4 positions later, at most twice" do
    session.advance!(requeue: true)
    expect(session.queue).to eq(items.map(&:id).insert(4, items[0].id))
    expect(session.current_item).to eq(items[1])

    3.times { session.advance! }
    expect(session.current_item).to eq(items[0])
    session.advance!(requeue: true)
    2.times { session.advance! }
    expect(session.current_item).to eq(items[0])
    session.advance!(requeue: true)
    expect(session.queue.count(items[0].id)).to eq(3)
  end

  it "requeues at the end when fewer items are left" do
    5.times { session.advance! }
    session.advance!(requeue: true)
    expect(session.current_item).to eq(items[5])
    expect(session).not_to be_finished
  end

  it "finishes after the last item" do
    6.times { session.advance! }
    expect(session).to be_finished
    expect(session.current_item).to be_nil
  end

  it "skips items whose card was suspended or deleted" do
    items[0].card.update!(suspended: true)
    items[1].card.destroy
    expect(session.current_item).to eq(items[2])
    expect(session.reload.position).to eq(2)
  end

  it "finishes when no item is left" do
    items.each { it.card.destroy }
    expect(session.current_item).to be_nil
    expect(session.reload).to be_finished
  end

  it "summarizes good ratings and struggled cards" do
    items[0].review!(1, study_session: session)
    items[0].review!(3, study_session: session)
    items[1].review!(4, study_session: session)
    items[2].review!(3)

    expect(session.good_count).to eq(2)
    expect(session.struggled_cards).to eq([ items[0].card ])
  end
end
