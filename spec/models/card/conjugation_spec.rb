require "rails_helper"

RSpec.describe Card::Conjugation do
  it "parses verb, tense and six forms, leaving out persons marked with -" do
    table = described_class.parse("llamarse (presente): me llamo, te llamas, se llama, nos llamamos, – , se llaman")
    expect([ table.verb, table.tense, table.title, table.key ]).to eq([ "llamarse", "presente", "llamarse (presente)", "llamarse (presente)" ])
    expect(table.rows.map(&:first)).to eq([ "yo", "tú", "él/ella", "nosotros", "ellos/ellas" ])
    expect(table.error).to be_nil
  end

  it "reads the table row by row with the first alternative" do
    expect(described_class.parse("oír (presente): oigo|oyo, oyes, oye, oímos, oís, oyen").spoken)
      .to eq("yo oigo, tú oyes, él oye, nosotros oímos, vosotros oís, ellos oyen")
  end

  it "needs six forms and at least one of them" do
    expect(described_class.parse("ir (presente): voy, vas").error).to eq("braucht 6 Formen, durch Komma getrennt (2 gefunden)")
    expect(described_class.parse("ir (presente): -, -, -, -, -, -").error).to eq("braucht mindestens eine Form")
  end

  it "formats the parts as the es field" do
    expect(described_class.format(verb: "ir ", tense: "presente", forms: [ "voy", "vas", "va", "vamos", "", "van" ]))
      .to eq("ir (presente): voy, vas, va, vamos, -, van")
  end

  it "leaves vocab and cloze text alone" do
    expect([ "el coche (Auto)", "la casa", "Yo (tener): {{tengo}}" ].map { described_class.match?(it) && Card.detect_kind(it) })
      .to eq([ false, false, "cloze" ])
  end
end
