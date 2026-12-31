class RemoveFromLessonTool < ApplicationTool
  tool_name "remove_from_lesson"
  title "Karten aus einer Lektion nehmen"
  description "Nimmt Karten aus einer Lektion. Die Karten selbst und ihr Lernfortschritt bleiben erhalten."
  input_schema(properties: { lesson_id: { type: "integer" }, card_ids: CARD_IDS_SCHEMA }, required: %w[lesson_id card_ids])
  annotations(idempotent_hint: true)

  def self.call(lesson_id:, card_ids:, server_context:)
    lesson = server_context[:user].lessons.find_by(id: lesson_id) or return lesson_not_found(lesson_id)
    removed = lesson.lesson_cards.where(card_id: card_ids).delete_all
    json(removed:, lesson: lesson_json(lesson))
  end
end
