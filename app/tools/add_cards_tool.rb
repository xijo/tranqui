class AddCardsTool < ApplicationTool
  tool_name "add_cards"
  title "Karten hinzufügen"
  description "Legt eine oder mehrere Karten an. Art wird automatisch erkannt: enthält 'es' {{…}}, ist es ein Lückentext, sonst eine Vokabel (beidseitig abgefragt). Konjugationstabellen mit add_conjugations anlegen."
  input_schema(
    properties: {
      cards: {
        type: "array", minItems: 1, maxItems: 200,
        items: {
          type: "object",
          properties: {
            es: { type: "string", description: "Spanische Seite. Vokabel: Wort/Phrase mit Artikel bei Substantiven ('el coche'). Alternativen mit '; ' trennen ('el coche; el carro'). " \
              "Lückentext: ganzer spanischer Satz, Lücken in {{…}}, alternative Lösungen mit | ('Yo {{tengo}} dos hermanos.', 'Ella {{es|está}} …')." },
            de: { type: "string", description: "Deutsche Seite. Vokabel: Übersetzung (Alternativen mit '; '). Lückentext: Übersetzung des ganzen Satzes." },
            hint: { type: "string", description: "Kurzer Hinweis, der beim Abfragen sichtbar ist, z.B. '(tener)' oder 'unregelmäßig, 1. Pers. Sg.'" },
            notes: { type: "string", description: "Notiz, die erst nach dem Antworten gezeigt wird (Grammatik, Eselsbrücke)." },
            tags: { type: "array", items: { type: "string" }, description: "Tags, kleingeschrieben mit Bindestrich, z.B. ['lektion-4','verb','unregelmaessig']" },
            directions: DIRECTIONS_SCHEMA.merge(description: "Nur Vokabeln: abzufragende Richtungen, Default beide.")
          },
          required: %w[es de]
        }
      }
    },
    required: %w[cards]
  )

  def self.call(cards:, server_context:)
    result = ImportCards.call(user: server_context[:user], entries: cards.map { it.slice(:es, :de, :hint, :notes, :tags, :directions) })
    data = {
      created: result.created.map { it.slice(:id, :kind, :es, :de).merge(tags: it.tag_names) },
      skipped_duplicates: result.skipped
    }
    data[:invalid] = result.invalid if result.invalid.any?
    json(data)
  end
end
