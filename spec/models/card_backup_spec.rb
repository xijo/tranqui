require "rails_helper"

RSpec.describe CardBackup do
  let(:user) { create(:user) }
  let(:now) { Time.zone.parse("2026-12-20 10:00") }

  it "dumps cards with tags and directions, and the learning progress on request" do
    card = create(:card, user:, es: "el perro", de: "der Hund", hint: "Tier", tag_names: "tiere a1", directions: %w[de_es])
    create(:card, :cloze, user:, suspended: true)
    card.review_items.sole.review!(3, now:)

    dump = described_class.dump(user.cards, now:)
    expect(dump[:version]).to eq(1)
    expect(dump[:cards].first).to eq("es" => "el perro", "de" => "der Hund", "hint" => "Tier", "notes" => nil,
      "suspended" => false, "tags" => %w[a1 tiere], "directions" => %w[de_es])
    expect(dump[:cards].last).to include("suspended" => true)
    expect(dump[:cards].last.keys).not_to include("directions", "review_items")

    item = described_class.dump(user.cards, progress: true, now:)[:cards].first["review_items"].sole
    expect(item).to include("direction" => "de_es", "reps" => 1, "last_review_at" => now.iso8601(6))
    expect(item["due"]).to eq(card.review_items.sole.due.iso8601(6))
  end

  it "round-trips through JSON into ImportCards entries" do
    card = create(:card, user:, tag_names: "tiere")
    card.review_items.first.review!(3, now:)
    json = JSON.generate(described_class.dump(user.cards, progress: true, now:))

    other = create(:user)
    result = ImportCards.call(user: other, entries: described_class.parse(json))
    restored = result.created.sole
    expect(restored.tag_names).to eq(%w[tiere])
    original = card.review_items.order(:direction).map { it.scheduler_state.to_h }
    expect(restored.review_items.order(:direction).map { it.scheduler_state.to_h }).to eq(original)
  end

  it "accepts a bare array of cards" do
    expect(described_class.parse('[{"es": "la casa", "de": "das Haus", "extra": 1}]')).to eq([ { es: "la casa", de: "das Haus" } ])
  end

  it "rejects files without cards" do
    expect { described_class.parse("nope") }.to raise_error(CardBackup::InvalidFile, "Die Datei ist kein gültiges JSON.")
    expect { described_class.parse('{"cards": 1}') }.to raise_error(CardBackup::InvalidFile, "Die Datei enthält keine Karten.")
    expect { described_class.parse(nil) }.to raise_error(CardBackup::InvalidFile)
  end
end
