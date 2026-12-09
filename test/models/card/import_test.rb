require "test_helper"

class Card::ImportTest < ActiveSupport::TestCase
  setup { @user = users(:one) }

  test "creates cards and skips duplicates by any alternative, case-insensitive" do
    result = Card::Import.new(@user).call([
      { es: "El Carro", de: "das Auto" },
      { es: "el perro; el can", de: "der Hund", tags: [ "Tiere" ] },
      { "es" => "el can", "de" => "der Hund" },
      { es: "Yo {{tengo}} un perro.", de: "Ich habe einen Hund.", hint: "tener" }
    ])

    assert_equal [ "el perro; el can", "Yo {{tengo}} un perro." ], result.created.map(&:es)
    assert_equal [ { es: "El Carro", existing_id: cards(:coche).id }, { es: "el can", existing_id: result.created.first.id } ], result.skipped
    assert_equal %w[tiere], result.created.first.tag_names
    assert_equal "tener", result.created.last.hint
  end

  test "duplicates only count within the same user" do
    result = Card::Import.new(@user).call([ { es: "el perro", de: "der Hund" } ])
    assert_equal 1, result.created.size
  end

  test "reports invalid entries and creates the rest" do
    result = Card::Import.new(@user).call([ { es: "", de: "x" }, { es: "la casa", de: "das Haus" } ])
    assert_equal [ "la casa" ], result.created.map(&:es)
    assert_equal "", result.invalid.first[:es]
    assert_includes result.invalid.first[:errors].join, "Spanisch"
  end

  test "respects directions" do
    card = Card::Import.new(@user).call([ { es: "la casa", de: "das Haus", directions: %w[de_es] } ]).created.first
    assert_equal %w[de_es], card.review_items.map(&:direction)
  end
end
