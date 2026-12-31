class UpdateLessonTool < ApplicationTool
  tool_name "update_lesson"
  title "Lektion ändern"
  description "Ändert Titel und/oder Beschreibung einer Lektion (nur übergebene Felder)."
  input_schema(
    properties: { id: { type: "integer" }, title: { type: "string" }, description: { type: %w[string null] } },
    required: %w[id]
  )

  def self.call(id:, server_context:, **changes)
    lesson = server_context[:user].lessons.find_by(id:) or return lesson_not_found(id)
    lesson.update(changes.slice(:title, :description)) ? json(lesson_json(lesson)) : error(lesson.errors.full_messages.to_sentence)
  end
end
