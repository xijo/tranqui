class SearchCardsTool < ApplicationTool
  tool_name "search_cards"
  title "Karten suchen"
  description "Sucht Karten per Freitext (es/de/notes) und/oder Tags. Gut, um Duplikate zu vermeiden oder Karten zum Bearbeiten zu finden."
  input_schema(
    properties: {
      q: { type: "string" },
      tags: { type: "array", items: { type: "string" } },
      kind: { type: "string", enum: Card.kinds.keys },
      limit: { type: "integer", maximum: 200 }
    }
  )
  annotations(read_only_hint: true)

  def self.call(server_context:, q: nil, tags: nil, kind: nil, limit: nil)
    cards = server_context[:user].cards.search(q).merge(Card.tagged_with_all(tags))
    cards = cards.where(kind:) if kind
    json(total: cards.count, cards: cards.includes(:tags).order(id: :desc).limit((limit || 50).clamp(1, 200)).map { card_json(it) })
  end
end
