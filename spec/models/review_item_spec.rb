require "rails_helper"

RSpec.describe ReviewItem do
  let(:card) { create(:card) }
  let(:item) { card.review_items.find_by!(direction: "de_es") }

  describe "#review!" do
    it "applies the scheduler and writes a log" do
      now = Time.zone.parse("2026-01-05 10:00")
      expected_due = item.preview(now)[3]

      expect { item.review!(3, answer: "el perro", result: "correct", now: now) }.to change(item.review_logs, :count).by(1)
      item.reload
      expect(item.due).to eq(expected_due)
      expect(item.state).to eq(Scheduler::State::LEARNING)
      expect(item.reps).to eq(1)
      expect(item.last_review_at).to eq(now)
      log = item.review_logs.last
      expect([ log.rating, log.answer, log.result, log.reviewed_at ]).to eq([ 3, "el perro", "correct", now ])
    end

    it "rejects invalid results" do
      expect { item.review!(3, result: "great") }.to raise_error(ActiveRecord::RecordInvalid)
    end
  end

  it "has scopes for new, seen, due and active items" do
    expect(described_class.unseen).to include(item)
    item.review!(1)
    expect(described_class.seen).to include(item)
    expect(described_class.due_by(Time.current)).not_to include(item)
    expect(described_class.due_by(2.minutes.from_now)).to include(item)

    card.update!(suspended: true)
    expect(described_class.active).not_to include(item)
  end
end
