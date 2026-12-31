class CreateLessonTool < ApplicationTool
  tool_name "create_lesson"
  title "Lektion anlegen"
  description "Legt eine Lektion an, z.B. ein Buchkapitel ('Kapitel 3') oder ein Thema ('Por y para'). " \
    "Mit from_tag kommen alle Karten dieses Tags mit (der Tag bleibt). Karten danach mit add_cards(lesson: …) oder add_to_lesson zuordnen."
  input_schema(
    properties: {
      title: { type: "string", description: "Kurzer Titel, eindeutig pro Nutzer. Ohne Titel und mit from_tag wird der Tag-Name genommen." },
      description: { type: "string", description: "Optional, ein Satz zum Inhalt." },
      from_tag: { type: "string", description: "Optional: ein vorhandener Tag, dessen Karten in die Lektion kommen." }
    }
  )

  def self.call(server_context:, title: nil, description: nil, from_tag: nil)
    result = CreateLesson.call(user: server_context[:user], attributes: { title:, description: }, tag: from_tag)
    result.success? ? json(lesson_json(result.lesson)) : error(result.error)
  end
end
