class DeleteLessonTool < ApplicationTool
  tool_name "delete_lesson"
  title "Lektion löschen"
  description "Löscht eine Lektion. Die Karten und ihr Lernfortschritt bleiben erhalten."
  input_schema(properties: { id: { type: "integer" } }, required: %w[id])
  annotations(destructive_hint: true)

  def self.call(id:, server_context:)
    lesson = server_context[:user].lessons.find_by(id:) or return lesson_not_found(id)
    lesson.destroy!
    json(deleted: lesson.slice(:id, :title))
  end
end
