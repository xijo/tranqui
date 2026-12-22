class GetRecentMistakesTool < ApplicationTool
  tool_name "get_recent_mistakes"
  title "Letzte Fehler"
  description "Die letzten Antworten, die falsch, fast richtig (Akzent, Artikel, Tippfehler) oder aufgedeckt waren, " \
    "mit der eigenen Antwort, neueste zuerst. Nutze das, um gezielte Übungssätze zu schreiben oder Fehlermuster zu erklären."
  input_schema(
    properties: {
      days: { type: "integer", minimum: 1, maximum: 90, description: "Zeitraum in Tagen, Default 14." },
      limit: { type: "integer", minimum: 1, maximum: 100, description: "Höchstens so viele Antworten, Default 30." }
    }
  )
  annotations(read_only_hint: true)

  RESULTS = %w[wrong accent article typo skipped].freeze

  def self.call(server_context:, days: nil, limit: nil)
    logs = ReviewLog.where(review_item: server_context[:user].review_items, result: RESULTS)
      .where(reviewed_at: (days || 14).clamp(1, 90).days.ago..)
      .order(reviewed_at: :desc).limit((limit || 30).clamp(1, 100)).includes(review_item: { card: :tags })

    json(logs.map do |log|
      { card: card_json(log.review_item.card).slice(:id, :kind, :es, :de, :tags), dir: log.review_item.direction,
        answer: log.answer, result: log.result, rating: log.rating, reviewed_at: log.reviewed_at.iso8601 }
    end)
  end
end
