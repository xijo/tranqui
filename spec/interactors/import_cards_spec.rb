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
end
