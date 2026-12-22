module CardsHelper
  KIND_LABELS = { "vocab" => "Vokabel", "cloze" => "Lücke", "conjugation" => "Konjugation" }.freeze

  # One line for the card list. Verb tables show their forms after the title.
  def card_display(card)
    case card.kind
    when "cloze" then cloze_display(card.es)
    when "conjugation"
      safe_join([ card.conjugation.title, tag.span(" · #{card.conjugation.rows.map { Card.first_gap_alternative(it.last) }.join(", ")}", class: "font-normal") ])
    else card.es
    end
  end

  # "Yo {{tengo|tenía}} un perro." -> "Yo <u>tengo</u> un perro."
  def cloze_display(es)
    safe_join(Card.cloze_parts(es).map { |type, text| type == :gap ? tag.u(Card.first_gap_alternative(text)) : text })
  end

  # "2 angelegt, 1 Duplikat übersprungen: el perro."
  def import_summary(result)
    parts = [ "#{result.created.size} angelegt" ]
    if result.skipped.any?
      parts << "#{result.skipped.size} #{result.skipped.one? ? "Duplikat" : "Duplikate"} übersprungen: #{result.skipped.pluck(:es).join(", ")}"
    end
    parts << "#{result.invalid.size} fehlerhaft: #{result.invalid.pluck(:es).join(", ")}" if result.invalid.any?
    "#{parts.join(", ")}."
  end
end
