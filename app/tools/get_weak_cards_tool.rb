class GetWeakCardsTool < ApplicationTool
  tool_name "get_weak_cards"
  title "Schwache Karten"
  description "Karten, die oft falsch beantwortet wurden (Lapses, hohe Schwierigkeit), inkl. der letzten falschen Antworten. " \
    "Nutze das, um gezielt neue Übungen (z.B. Lückentexte zur selben Verbform) zu erstellen oder Fehler zu erklären."
  input_schema(
    properties: {
      limit: { type: "integer", maximum: 100 },
      tags: { type: "array", items: { type: "string" } }
    }
  )
  annotations(read_only_hint: true)

  WRONG_ANSWERS = 3

  def self.call(server_context:, limit: nil, tags: nil)
    items = server_context[:user].review_items.merge(Card.tagged_with_all(tags))
      .where(reps: 1..).where("review_items.lapses > 0 OR review_items.difficulty > 6")
      .order(lapses: :desc, difficulty: :desc).limit((limit || 20).clamp(1, 100)).includes(card: :tags)

    json(items.map do |item|
      card_json(item.card).merge(dir: item.direction, lapses: item.lapses, reps: item.reps, difficulty: item.difficulty.round(1),
        recent_wrong_answers: recent_wrong_answers(item))
    end)
  end

  # "la coche | el auto", newest first, or nil
  def self.recent_wrong_answers(item)
    item.review_logs.where.not(result: "correct").where.not(answer: nil)
      .order(reviewed_at: :desc).limit(WRONG_ANSWERS).pluck(:answer).join(" | ").presence
  end
  private_class_method :recent_wrong_answers
end
