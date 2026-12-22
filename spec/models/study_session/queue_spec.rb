require "rails_helper"

RSpec.describe StudySession::Queue do
  let(:user) { create(:user) }
  let(:now) { Time.current }

  def build(**filter) = described_class.build(user, PracticeFilter.new(**filter), now:)
  def items_of(card) = card.review_items.order(:direction).to_a

  def make_due(item, lapses: 0, difficulty: 5.0, stability: 3.0, due: 1.hour.ago)
    item.update!(state: Scheduler::State::REVIEW, reps: 3, lapses:, difficulty:, stability:, due:)
  end

  it "fills due items with at most 10 new ones in due mode" do
    due_card = create(:card, user:, es: "el coche")
    due_card.review_items.each { make_due(it) }
    make_due(create(:card, user:, es: "la moto", directions: %w[de_es]).review_items.first, due: 1.day.from_now)
    12.times { create(:card, user:, es: "palabra #{it}", directions: %w[de_es]) }

    ids = build(mode: "due", limit: 20)
    expect(ids.size).to eq(12)
    expect(ids).to include(*due_card.review_item_ids)
  end

  it "picks es_de items for listening" do
    card = create(:card, user:, es: "el perro")
    expect(build(directions: %w[listen])).to eq(card.review_items.where(direction: "es_de").ids)
  end

  it "limits due mode to the session size" do
    3.times { create(:card, user:, es: "palabra #{it}", directions: %w[de_es]).review_items.each { make_due(it) } }
    expect(build(mode: "due", limit: 2).size).to eq(2)
  end

  it "picks only unseen items in new mode" do
    seen = create(:card, user:, es: "el coche", directions: %w[de_es])
    make_due(seen.review_items.first)
    fresh = create(:card, user:, es: "la moto", directions: %w[de_es])
    expect(build(mode: "new")).to eq(fresh.review_item_ids)
  end

  it "picks the weakest seen items in weak mode" do
    cards = %w[a b c d].map { create(:card, user:, es: it, directions: %w[de_es]) }
    make_due(cards[0].review_items.first, lapses: 3)
    make_due(cards[1].review_items.first, lapses: 1, difficulty: 8.0)
    make_due(cards[2].review_items.first, lapses: 1, difficulty: 4.0)
    expect(build(mode: "weak", limit: 2)).to match_array(cards[0..1].flat_map(&:review_item_ids))
  end

  it "filters by direction, all tags, active cards and the user" do
    match = create(:card, user:, tag_names: %w[lektion-1 tiere])
    create(:card, user:, es: "la casa", tag_names: %w[lektion-1])
    create(:card, user:, es: "el gato", tag_names: %w[lektion-1 tiere], suspended: true)
    create(:card, es: "el pez", tag_names: %w[lektion-1 tiere])

    expect(build(directions: %w[es_de], tags: %w[lektion-1 tiere])).to eq([ match.review_items.find_by!(direction: "es_de").id ])
  end

  it "keeps both directions of a card apart" do
    cards = 3.times.map { create(:card, user:, es: "palabra #{it}") }
    card_of = cards.flat_map(&:review_items).to_h { [ it.id, it.card_id ] }

    20.times do
      sequence = build.map { card_of[it] }
      expect(sequence.each_cons(2).none? { |a, b| a == b }).to be(true), sequence.inspect
    end
  end
end
