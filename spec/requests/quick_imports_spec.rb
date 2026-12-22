require "rails_helper"

RSpec.describe "Quick import" do
  let(:user) { create(:user) }

  before { sign_in_as user }

  it "creates cards with the given tags and reports duplicates" do
    create(:card, user:, es: "el coche; el carro", de: "das Auto")

    post quick_import_path, params: { tags: "Lektion-5 Verb", text: <<~TEXT }
      # Kommentar
      el perro = der Hund
      el carro = das Auto
      Yo {{tengo}} dos hermanos. = Ich habe zwei Geschwister. | tener
      kaputt
    TEXT

    expect(response).to redirect_to(new_quick_import_path(tags: "Lektion-5 Verb"))
    expect(flash[:notice]).to eq("2 angelegt, 1 Duplikat übersprungen: el carro.")
    cloze = user.cards.find_by!(kind: "cloze")
    expect(cloze).to have_attributes(hint: "tener", tag_names: %w[lektion-5 verb])

    follow_redirect!
    expect(response.parsed_body.at_css("#tags")["value"]).to eq("Lektion-5 Verb")
  end

  it "creates verb tables and reports a wrong number of forms" do
    post quick_import_path, params: { text: <<~TEXT }
      ser (presente): soy, eres, es, somos, sois, son = sein | unregelmäßig
      ir (presente): voy, vas = gehen
    TEXT
    expect(flash[:notice]).to eq("1 angelegt, 1 fehlerhaft: ir (presente): voy, vas.")
    expect(user.cards.sole).to have_attributes(kind: "conjugation", de: "sein", hint: "unregelmäßig")
  end

  it "refuses more than 1000 lines at once" do
    post quick_import_path, params: { text: "a = b\n" * 1001 }
    expect(flash[:alert]).to eq("Höchstens 1000 Zeilen auf einmal.")
    expect(user.cards).to be_empty
  end

  it "refuses text without a valid line" do
    post quick_import_path, params: { text: "# nur ein Kommentar\nkaputt" }
    expect(flash[:alert]).to eq("Keine gültige Zeile.")
    expect(user.cards).to be_empty
  end
end
