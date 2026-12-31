class AddToLessonTool < ApplicationTool
  tool_name "add_to_lesson"
  title "Karten einer Lektion zuordnen"
  description "Ordnet vorhandene Karten (ids aus search_cards) einer Lektion zu. Karten, die schon drin sind, bleiben einfach drin."
  input_schema(properties: { lesson_id: { type: "integer" }, card_ids: CARD_IDS_SCHEMA }, required: %w[lesson_id card_ids])
  annotations(idempotent_hint: true)

  def self.call(lesson_id:, card_ids:, server_context:)
    user = server_context[:user]
    lesson = user.lessons.find_by(id: lesson_id) or return lesson_not_found(lesson_id)
    found = user.cards.where(id: card_ids).pluck(:id)
    lesson.add_cards(found)
    data = { lesson: lesson_json(lesson) }
    data[:not_found] = card_ids - found if (card_ids - found).any?
    json(data)
  end
end
