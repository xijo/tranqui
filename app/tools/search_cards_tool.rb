class SearchCardsTool < ApplicationTool
  tool_name "search_cards"
  title "Karten suchen"
  description "Sucht Karten per Freitext (es/de/notes), Tags und/oder Lektion. Gut, um Duplikate zu vermeiden oder Karten zum Bearbeiten zu finden."
  input_schema(
    properties: {
      q: { type: "string" },
      tags: { type: "array", items: { type: "string" } },
      kind: { type: "string", enum: Card.kinds.keys },
      lesson: { type: %w[integer string], description: "Nur Karten dieser Lektion: id oder genauer Titel." },
      limit: { type: "integer", maximum: 200 }
    }
  )
  annotations(read_only_hint: true)

  def self.call(server_context:, q: nil, tags: nil, kind: nil, lesson: nil, limit: nil)
    user = server_context[:user]
    cards = user.cards.search(q).merge(Card.tagged_with_all(tags))
    cards = cards.where(kind:) if kind
    if lesson
      target = find_lesson(user, lesson) or return lesson_not_found(lesson)
      cards = cards.merge(Card.in_lesson(target.id))
    end
    json(total: cards.count, cards: cards.includes(:tags, :lessons).order(id: :desc).limit((limit || 50).clamp(1, 200)).map { card_json(it) })
  end
end
