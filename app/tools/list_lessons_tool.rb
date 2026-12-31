class ListLessonsTool < ApplicationTool
  tool_name "list_lessons"
  title "Lektionen auflisten"
  description "Alle Lektionen in ihrer Reihenfolge, mit Anzahl Karten, Status (neu / im Lernen / sicher, gezählt pro Karte) " \
    "und wann zuletzt geübt. Vor dem Anlegen von Karten für ein Kapitel prüfen, ob es die Lektion schon gibt."
  annotations(read_only_hint: true)

  def self.call(server_context:)
    lessons = server_context[:user].lessons.ordered.includes(:lesson_cards)
    last_reviewed_at = lessons.last_reviewed_at
    json(lessons: lessons.map { lesson_json(it, last_reviewed_at: last_reviewed_at[it.id]) })
  end
end
