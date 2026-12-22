class AddConjugationsTool < ApplicationTool
  tool_name "add_conjugations"
  title "Konjugationstabellen hinzufügen"
  description "Legt Konjugationskarten an: ein Verb in einer Zeit mit allen sechs Formen, abgefragt als Tabelle. " \
    "Gleiches Verb in gleicher Zeit gilt als Duplikat und wird übersprungen."
  input_schema(
    properties: {
      conjugations: {
        type: "array", minItems: 1, maxItems: 100,
        items: {
          type: "object",
          properties: {
            verb: { type: "string", description: "Infinitiv, z.B. 'tener' oder 'llamarse'." },
            tense: { type: "string", description: "Zeit auf Spanisch, kleingeschrieben, z.B. 'presente', 'pretérito indefinido', 'futuro'." },
            forms: {
              type: "array", minItems: 6, maxItems: 6, items: { type: "string" },
              description: "Sechs Formen in der Reihenfolge yo, tú, él/ella, nosotros, vosotros, ellos/ellas, ohne Pronomen " \
                "('tengo'). Reflexiv mit Pronomen ('me llamo'). Alternativen mit | ('oigo|oyo'). '-' lässt eine Person aus."
            },
            de: { type: "string", description: "Deutsche Bedeutung des Infinitivs, z.B. 'haben'." },
            hint: { type: "string", description: "Hinweis beim Abfragen, z.B. 'unregelmäßig' oder 'e → ie'." },
            notes: { type: "string", description: "Notiz nach dem Antworten (Regel, Eselsbrücke)." },
            tags: { type: "array", items: { type: "string" }, description: "Tags wie bei add_cards, z.B. ['verb','presente']" }
          },
          required: %w[verb tense forms de]
        }
      }
    },
    required: %w[conjugations]
  )

  def self.call(conjugations:, server_context:)
    entries = conjugations.map do |conjugation|
      conjugation.slice(:de, :hint, :notes, :tags).merge(es: Card::Conjugation.format(**conjugation.slice(:verb, :tense, :forms)))
    end
    result = ImportCards.call(user: server_context[:user], entries:)
    data = {
      created: result.created.map { it.slice(:id, :kind, :es, :de).merge(tags: it.tag_names) },
      skipped_duplicates: result.skipped
    }
    data[:invalid] = result.invalid if result.invalid.any?
    json(data)
  end
end
