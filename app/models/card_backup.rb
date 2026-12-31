# JSON export and import of a user's cards. With progress, each card carries the FSRS state of its review items.
#
#   { "version": 1, "exported_at": "…", "cards": [
#     { "es": "el perro", "de": "der Hund", "hint": null, "notes": null, "tags": ["tiere"], "suspended": false,
#       "lessons": ["Kapitel 1"], "directions": ["de_es", "es_de"], "review_items": [{ "direction": "de_es", "due": "…", "stability": 3.2, … }] } ] }
class CardBackup
  VERSION = 1
  CARD_ATTRIBUTES = %w[es de hint notes suspended].freeze

  class InvalidFile < StandardError; end

  def self.dump(cards, progress: false, now: Time.current)
    cards = cards.includes(:tags, :lessons, :review_items).order(:id)
    { version: VERSION, exported_at: now.iso8601, cards: cards.map { card_entry(it, progress:) } }
  end

  # Accepts a dump or a bare array of cards. Returns entries for ImportCards.
  def self.parse(json)
    data = JSON.parse(json.to_s)
    cards = data.is_a?(Hash) ? data["cards"] : data
    raise InvalidFile, "Die Datei enthält keine Karten." unless cards.is_a?(Array) && cards.all?(Hash)

    cards.map { import_entry(it) }
  rescue JSON::ParserError
    raise InvalidFile, "Die Datei ist kein gültiges JSON."
  end

  def self.card_entry(card, progress:)
    entry = card.slice(*CARD_ATTRIBUTES).merge("tags" => card.tag_names)
    entry["lessons"] = card.lessons.map(&:title).sort if card.lessons.any?
    entry["directions"] = card.directions if card.vocab?
    entry["review_items"] = card.review_items.sort_by(&:direction).map { item_entry(it) } if progress
    entry
  end

  def self.item_entry(item)
    { "direction" => item.direction }.merge(item.scheduler_state.to_h.stringify_keys).tap do |entry|
      entry["due"] = entry["due"]&.iso8601(6)
      entry["last_review_at"] = entry["last_review_at"]&.iso8601(6)
    end
  end

  def self.import_entry(card)
    entry = card.slice(*CARD_ATTRIBUTES, "tags", "lessons", "directions").symbolize_keys
    entry[:review_items] = card["review_items"].select { it.is_a?(Hash) } if card["review_items"].is_a?(Array)
    entry
  end

  private_class_method :card_entry, :item_entry, :import_entry
end
