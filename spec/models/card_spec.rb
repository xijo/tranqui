require "rails_helper"

RSpec.describe Card do
  let(:user) { create(:user) }

  def directions(card) = card.review_items.map(&:direction).sort

  it "detects the kind from {{…}}" do
    expect(user.cards.create!(es: "el perro", de: "der Hund")).to be_vocab
    expect(user.cards.create!(es: "Yo {{tengo}} un perro.", de: "Ich habe einen Hund.")).to be_cloze
  end

  it "gives vocab both directions by default and cloze exactly one item" do
    expect(directions(create(:card, user:))).to eq(%w[de_es es_de])
    expect(directions(create(:card, :cloze, user:))).to eq(%w[cloze])
  end

  it "lets directions be deselected per card, but not all" do
    card = create(:card, user:, directions: %w[de_es])
    expect(directions(card)).to eq(%w[de_es])

    card.update!(directions: %w[de_es es_de])
    expect(directions(card.reload)).to eq(%w[de_es es_de])

    expect(card.update(directions: [])).to be(false)
    expect(card.errors[:directions]).to be_present
  end

  it "replaces the review items when the kind changes" do
    card = create(:card, user:, es: "el coche", de: "das Auto")
    card.update!(es: "El {{coche}} es rojo.", de: "Das Auto ist rot.")
    expect(directions(card.reload)).to eq(%w[cloze])

    card.update!(es: "el coche", de: "das Auto")
    expect(directions(card.reload)).to eq(%w[de_es es_de])
  end

  it "keeps existing review items when the text changes" do
    card = create(:card, user:)
    item = card.review_items.find_by!(direction: "de_es")
    item.review!(3)
    card.update!(de: "der Hund; der Köter")
    expect(item.reload.reps).to eq(1)
  end

  it "strips text and blanks hint and notes" do
    card = user.cards.create!(es: "  el perro ", de: " der Hund ", hint: "  ", notes: "")
    expect([ card.es, card.de, card.hint, card.notes ]).to eq([ "el perro", "der Hund", nil, nil ])
  end

  it "requires es and de" do
    card = user.cards.new(es: " ", de: "")
    expect(card).not_to be_valid
    expect(card.errors).to be_of_kind(:es, :blank)
    expect(card.errors).to be_of_kind(:de, :blank)
  end

  it "normalizes, deduplicates and scopes tag names to the user" do
    existing = user.tags.create!(name: "lektion-1")
    card = create(:card, user:, tag_names: "Lektion-1, Tiere tiere")
    expect(card.tag_names).to eq(%w[lektion-1 tiere])
    expect(card.tags.find_by(name: "lektion-1")).to eq(existing)

    other = create(:card, es: "el gato", de: "die Katze", tag_names: [ "Lektion 1" ])
    expect(other.tags.first).not_to eq(existing)
  end

  it "filters by all given tags" do
    coche = create(:card, user:, es: "el coche", tag_names: %w[lektion-1])
    perro = create(:card, user:, tag_names: %w[lektion-1 tiere])
    expect(user.cards.tagged_with_all(%w[lektion-1 Tiere])).to contain_exactly(perro)
    expect(user.cards.tagged_with_all(%w[lektion-1])).to contain_exactly(coche, perro)
    expect(user.cards.tagged_with_all([]).count).to eq(2)
  end

  it "searches es, de and notes, case-insensitive, with LIKE wildcards taken literally" do
    user = create(:user)
    perro = create(:card, user:, es: "el perro", de: "der Hund")
    casa = create(:card, user:, es: "la casa", de: "das Haus", notes: "100% sicher")
    expect(user.cards.search("HUND")).to eq([ perro ])
    expect(user.cards.search("100%")).to eq([ casa ])
    expect(user.cards.search("%")).to eq([ casa ])
    expect(user.cards.search(" ")).to contain_exactly(perro, casa)
  end

  it "splits alternatives" do
    expect(described_class.alternatives(" El Coche ;el carro; ")).to eq([ "el coche", "el carro" ])
  end

  it "removes review items and logs on destroy" do
    card = create(:card, user:)
    card.review_items.first.review!(3)
    expect { card.destroy }.to change(ReviewItem, :count).by(-2).and change(ReviewLog, :count).by(-1)
  end
end

RSpec.describe Card, "cloze display" do
  it "splits cloze text into text and gaps" do
    expect(described_class.cloze_parts("{{a}} {{b|c}}. Ok")).to eq([ [ :gap, "a" ], [ :text, " " ], [ :gap, "b|c" ], [ :text, ". Ok" ] ])
  end

  it "shows cloze cards with the first alternative of each gap" do
    card = build(:card, es: "Yo {{tengo}} dos {{ hermanos|hermanas}}.")
    card.validate
    expect(card.display_es).to eq("Yo tengo dos hermanos.")
    expect(build(:card, es: "el perro").display_es).to eq("el perro")
  end

  it "speaks alternatives as a list" do
    expect(build(:card, es: "el coche; el carro").spoken_es).to eq("el coche, el carro")
  end

  describe "conjugation" do
    it "detects verb tables and quizzes them as one item" do
      card = create(:card, :conjugation)
      expect(card).to be_conjugation
      expect(card.review_items.map(&:direction)).to eq(%w[conjugation])
      expect([ card.display_es, card.spoken_es ]).to eq([ "tener (presente)", "yo tengo, tú tienes, él tiene, nosotros tenemos, ellos tienen" ])
    end

    it "reports a table with the wrong number of forms" do
      card = build(:card, es: "ir (presente): voy, vas, va")
      expect(card).not_to be_valid
      expect(card.errors.full_messages).to eq([ "Spanisch braucht 6 Formen, durch Komma getrennt (3 gefunden)" ])
    end

    it "treats the same verb and tense as a duplicate" do
      expect(Card.duplicate_keys("Tener (presente): x, x, x, x, x, x")).to eq([ "tener (presente)" ])
      expect(Card.duplicate_keys("el coche; el carro")).to eq([ "el coche", "el carro" ])
    end
  end

  it "is a leech from four lapses" do
    card = create(:card)
    expect(card).not_to be_leech
    card.review_items.first.update!(lapses: 4)
    expect(card.reload).to be_leech
  end
end
