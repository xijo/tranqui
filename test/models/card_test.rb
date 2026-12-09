require "test_helper"

class CardTest < ActiveSupport::TestCase
  setup { @user = users(:one) }

  test "detects kind from {{…}}" do
    assert @user.cards.create!(es: "el perro", de: "der Hund").vocab?
    assert @user.cards.create!(es: "Yo {{tengo}} un perro.", de: "Ich habe einen Hund.").cloze?
  end

  test "vocab gets both directions by default, cloze exactly one item" do
    vocab = @user.cards.create!(es: "el perro", de: "der Hund")
    assert_equal %w[de_es es_de], vocab.review_items.map(&:direction).sort
    cloze = @user.cards.create!(es: "Yo {{tengo}} un perro.", de: "Ich habe einen Hund.")
    assert_equal %w[cloze], cloze.review_items.map(&:direction)
  end

  test "directions can be deselected per card but not all" do
    card = @user.cards.create!(es: "el perro", de: "der Hund", directions: %w[de_es])
    assert_equal %w[de_es], card.review_items.map(&:direction)

    card.update!(directions: %w[de_es es_de])
    assert_equal %w[de_es es_de], card.reload.review_items.map(&:direction).sort

    assert_not card.update(directions: [])
    assert card.errors.of_kind?(:directions, :invalid) || card.errors[:directions].any?
  end

  test "changing the kind replaces the review items and keeps progress of the rest" do
    card = cards(:coche)
    card.update!(es: "El {{coche}} es rojo.", de: "Das Auto ist rot.")
    assert_equal %w[cloze], card.reload.review_items.map(&:direction)

    card.update!(es: "el coche", de: "das Auto")
    assert_equal %w[de_es es_de], card.reload.review_items.map(&:direction).sort
  end

  test "editing text keeps existing review items" do
    item = review_items(:coche_de_es)
    item.review!(3)
    cards(:coche).update!(de: "das Auto; der Wagen")
    assert_equal 1, item.reload.reps
  end

  test "strips text and blanks hint and notes" do
    card = @user.cards.create!(es: "  el perro ", de: " der Hund ", hint: "  ", notes: "")
    assert_equal [ "el perro", "der Hund", nil, nil ], [ card.es, card.de, card.hint, card.notes ]
  end

  test "requires es and de" do
    card = @user.cards.new(es: " ", de: "")
    assert_not card.valid?
    assert card.errors.of_kind?(:es, :blank)
    assert card.errors.of_kind?(:de, :blank)
  end

  test "tag names are normalized, deduplicated and scoped to the user" do
    card = @user.cards.create!(es: "el perro", de: "der Hund", tag_names: "Lektion-1, Tiere tiere")
    assert_equal %w[lektion-1 tiere], card.tag_names
    assert_equal tags(:lektion_1), card.tags.find_by(name: "lektion-1")

    other = users(:two).cards.create!(es: "el gato", de: "die Katze", tag_names: [ "Lektion 1" ])
    assert_not_equal tags(:lektion_1), other.tags.first
  end

  test "tagged_with_all requires every tag" do
    card = @user.cards.create!(es: "el perro", de: "der Hund", tag_names: %w[lektion-1 tiere])
    assert_equal [ card ], @user.cards.tagged_with_all(%w[lektion-1 Tiere]).to_a
    assert_equal [ cards(:coche), card ].sort, @user.cards.tagged_with_all(%w[lektion-1]).to_a.sort
    assert_equal @user.cards.count, @user.cards.tagged_with_all([]).count
  end

  test "alternatives" do
    assert_equal [ "el coche", "el carro" ], Card.alternatives(" El Coche ;el carro; ")
  end

  test "destroying a card removes items and logs" do
    review_items(:coche_de_es).review!(3)
    assert_difference -> { ReviewItem.count } => -2, -> { ReviewLog.count } => -1 do
      cards(:coche).destroy
    end
  end
end
