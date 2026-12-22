# Demo user with A1 cards (lessons 1–2) and cloze sentences for ser/estar and tener.
# Sign in as demo@tranqui.test / tranqui-demo. Idempotent: duplicates are skipped.
demo = User.find_or_create_by!(email: "demo@tranqui.test") { it.password = "tranqui-demo"; it.approved_at = Time.current }

ImportCards.call(user: demo, entries: [
  { es: "hola", de: "hallo", tags: %w[lektion-1] },
  { es: "adiós", de: "tschüss; auf Wiedersehen", tags: %w[lektion-1] },
  { es: "gracias", de: "danke", tags: %w[lektion-1] },
  { es: "por favor", de: "bitte", tags: %w[lektion-1] },
  { es: "el nombre", de: "der Name", tags: %w[lektion-1] },
  { es: "el amigo; la amiga", de: "der Freund; die Freundin", tags: %w[lektion-1] },
  { es: "la ciudad", de: "die Stadt", tags: %w[lektion-1] },
  { es: "la casa", de: "das Haus", tags: %w[lektion-2] },
  { es: "el hermano", de: "der Bruder", tags: %w[lektion-2 familie] },
  { es: "la hermana", de: "die Schwester", tags: %w[lektion-2 familie] },
  { es: "(se) llamar", de: "heißen", notes: "Me llamo Ana. – Ich heiße Ana.", tags: %w[lektion-2 verb] },
  { es: "Ella {{es}} de Alemania y {{está}} en Madrid.", de: "Sie ist aus Deutschland und ist in Madrid.",
    hint: "ser/estar", notes: "Herkunft mit ser, Ort mit estar.", tags: %w[lektion-2 ser-estar] },
  { es: "Nosotros {{estamos}} cansados.", de: "Wir sind müde.", hint: "estar", tags: %w[lektion-2 ser-estar] },
  { es: "Mi hermano {{es}} profesor.", de: "Mein Bruder ist Lehrer.", hint: "ser", tags: %w[lektion-2 ser-estar familie] },
  { es: "Yo {{tengo}} dos {{hermanos|hermanas}}.", de: "Ich habe zwei Geschwister.", hint: "tener", tags: %w[lektion-2 tener familie] },
  { es: "¿Cuántos años {{tienes}}?", de: "Wie alt bist du?", hint: "tener", tags: %w[lektion-2 tener] },
  { es: "ser (presente): soy, eres, es, somos, sois, son", de: "sein", hint: "unregelmäßig", tags: %w[lektion-2 ser-estar verb] },
  { es: "tener (presente): tengo, tienes, tiene, tenemos, tenéis, tienen", de: "haben", hint: "e → ie", tags: %w[lektion-2 tener verb] }
])
