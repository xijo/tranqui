require "rails_helper"

RSpec.describe ImportCards do
  let(:user) { create(:user) }

  it "creates cards and skips duplicates by any alternative, case-insensitive" do
    coche = create(:card, user:, es: "el coche; el carro", de: "das Auto")
    result = described_class.call(user:, entries: [
      { es: "El Carro", de: "das Auto" },
      { es: "el perro; el can", de: "der Hund", tags: [ "Tiere" ] },
      { "es" => "el can", "de" => "der Hund" },
      { es: "Yo {{tengo}} un perro.", de: "Ich habe einen Hund.", hint: "tener" }
    ])

    expect(result).to be_success
    expect(result.created.map(&:es)).to eq([ "el perro; el can", "Yo {{tengo}} un perro." ])
    expect(result.skipped).to eq([ { es: "El Carro", existing_id: coche.id }, { es: "el can", existing_id: result.created.first.id } ])
    expect(result.created.first.tag_names).to eq(%w[tiere])
    expect(result.created.last.hint).to eq("tener")
  end

  it "counts duplicates only within the same user" do
    create(:card, es: "el perro")
    expect(described_class.call(user:, entries: [ { es: "el perro", de: "der Hund" } ]).created.size).to eq(1)
  end

  it "reports invalid entries and creates the rest" do
    result = described_class.call(user:, entries: [ { es: "", de: "x" }, { es: "la casa", de: "das Haus" } ])
    expect(result.created.map(&:es)).to eq([ "la casa" ])
    expect(result.invalid.first[:es]).to eq("")
    expect(result.invalid.first[:errors].join).to include("Spanisch")
  end

  it "respects directions" do
    card = described_class.call(user:, entries: [ { es: "la casa", de: "das Haus", directions: %w[de_es] } ]).created.first
    expect(card.review_items.map(&:direction)).to eq(%w[de_es])
  end

  it "keeps the suspended flag and restores learning progress per direction" do
    due = Time.zone.parse("2027-01-05 08:00")
    card = described_class.call(user:, entries: [ {
      es: "la casa", de: "das Haus", suspended: true,
      review_items: [ { "direction" => "es_de", "due" => due.iso8601, "stability" => 4.5, "reps" => 2, "state" => 2, "unknown" => 1 },
                      { "direction" => "cloze", "reps" => 9 } ]
    } ]).created.sole

    expect(card).to be_suspended
    expect(card.review_items.find_by!(direction: "es_de")).to have_attributes(due:, stability: 4.5, reps: 2, state: 2)
    expect(card.review_items.find_by!(direction: "de_es")).to have_attributes(reps: 0, state: 0)
  end

  it "fails and creates nothing when a learning progress cannot be stored" do
    result = described_class.call(user:, entries: [ { es: "la casa", de: "das Haus" },
      { es: "el perro", de: "der Hund", review_items: [ { "direction" => "es_de", "due" => "kaputt" } ] } ])
    expect(result).to be_failure
    expect(result.error).to eq("Der Lernstand in der Datei ist ungültig.")
    expect(Card.where(user:)).to be_empty
  end

  it "puts new cards and skipped duplicates into the given lesson" do
    lesson = create(:lesson, user:)
    known = create(:card, user:, es: "el perro")
    result = described_class.call(user:, lesson:, entries: [ { es: "el perro", de: "der Hund" }, { es: "el gato", de: "die Katze" } ])
    expect(lesson.cards).to contain_exactly(known, *result.created)
  end

  it "creates lessons by title from the entries" do
    existing = create(:lesson, user:, title: "Kapitel 1")
    result = described_class.call(user:, entries: [
      { es: "el gato", de: "die Katze", lessons: [ "Kapitel 1", "Tiere" ] },
      { es: "el pez", de: "der Fisch", lessons: [ "Tiere" ] }
    ])
    expect(existing.cards.map(&:es)).to eq([ "el gato" ])
    expect(user.lessons.find_by!(title: "Tiere").cards.map(&:es)).to contain_exactly("el gato", "el pez")
    expect(result.created.size).to eq(2)
  end

  it "refuses another user's lesson" do
    result = described_class.call(user:, lesson: create(:lesson), entries: [ { es: "el gato", de: "die Katze" } ])
    expect(result.error).to eq("Unbekannte Lektion.")
    expect(user.cards).to be_empty
  end
end
