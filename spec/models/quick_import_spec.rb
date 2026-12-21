require "rails_helper"

RSpec.describe QuickImport do
  it "parses cards, hints and errors, and skips comments and blank lines" do
    lines = described_class.parse(<<~TEXT)
      # Lektion 1
      el perro = der Hund

      Yo {{tengo}} dos hermanos. = Ich habe zwei Geschwister. | tener
      la ecuación = a = b
      Ella {{es|está}} aquí = Sie ist hier|kein Hinweis
      sin igual
       = nur deutsch
    TEXT

    expect(lines.map(&:entry)).to eq([
      { es: "el perro", de: "der Hund" },
      { es: "Yo {{tengo}} dos hermanos.", de: "Ich habe zwei Geschwister.", hint: "tener" },
      { es: "la ecuación", de: "a = b" },
      { es: "Ella {{es|está}} aquí", de: "Sie ist hier|kein Hinweis" },
      nil,
      nil
    ])
    expect(lines.last(2).map { [ it.text, it.error ] }).to eq([ [ "sin igual", "kein =" ], [ "= nur deutsch", "Seite fehlt" ] ])
  end
end
