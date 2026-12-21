class UpdateCardTool < ApplicationTool
  tool_name "update_card"
  title "Karte ändern"
  description "Ändert Felder einer Karte (nur übergebene Felder). tags ersetzt die Tag-Liste komplett. suspended=true pausiert die Karte."
  input_schema(
    properties: {
      id: { type: "integer" },
      es: { type: "string" },
      de: { type: "string" },
      hint: { type: %w[string null] },
      notes: { type: %w[string null] },
      tags: { type: "array", items: { type: "string" } },
      suspended: { type: "boolean" },
      directions: DIRECTIONS_SCHEMA
    },
    required: %w[id]
  )

  def self.call(id:, server_context:, **changes)
    card = server_context[:user].cards.find_by(id:)
    return not_found(id) unless card

    card.assign_attributes(changes.slice(:es, :de, :hint, :notes, :suspended))
    card.tag_names = changes[:tags] if changes.key?(:tags)
    card.directions = changes[:directions] if changes.key?(:directions)

    card.save ? json(card_json(card.reload, items: true)) : error(card.errors.full_messages.to_sentence)
  end
end
