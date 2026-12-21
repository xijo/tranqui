require "rails_helper"

RSpec.describe PracticeStats do
  let(:user) { create(:user) }

  it "counts due, new and today's reviews of active cards of the user only" do
    card = create(:card, user:)
    due_item, new_item = card.review_items.order(:direction).to_a
    travel_to(2.days.ago) { due_item.review!(3) }
    create(:card, :cloze, user:, suspended: true)
    create(:card)

    stats = described_class.new(user)
    expect([ stats.due, stats.new, stats.reviewed_today ]).to eq([ 1, 1, 0 ])

    new_item.review!(3)
    expect(described_class.new(user).reviewed_today).to eq(1)
  end
end
