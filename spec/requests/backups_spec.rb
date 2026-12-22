require "rails_helper"

RSpec.describe "Backups" do
  let(:user) { create(:user) }

  before { sign_in_as user }

  it "exports own cards as a JSON file, with progress on request" do
    create(:card, user:, es: "el perro", tag_names: "tiere")
    create(:card, es: "el gato")

    get backup_path(format: :json)
    expect(response.headers["Content-Disposition"]).to include("attachment", "tranqui-#{Date.current.iso8601}.json")
    cards = JSON.parse(response.body)["cards"]
    expect(cards.map { it["es"] }).to eq([ "el perro" ])
    expect(cards.first).not_to have_key("review_items")

    get backup_path(format: :json, progress: 1)
    expect(JSON.parse(response.body)["cards"].first["review_items"].map { it["direction"] }).to eq(%w[de_es es_de])
  end

  it "imports a file and skips existing cards" do
    create(:card, user:, es: "el perro")
    file = Rack::Test::UploadedFile.new(StringIO.new(JSON.generate(cards: [
      { es: "el perro", de: "der Hund" }, { es: "la casa", de: "das Haus", tags: [ "haus" ] }
    ])), "application/json", original_filename: "tranqui.json")

    post backup_path, params: { file: }
    expect(response).to redirect_to(settings_path)
    expect(flash[:notice]).to eq("1 angelegt, 1 Duplikat übersprungen: el perro.")
    expect(user.cards.find_by!(es: "la casa").tag_names).to eq(%w[haus])
  end

  it "rejects an invalid file" do
    file = Rack::Test::UploadedFile.new(StringIO.new("kein json"), "application/json", original_filename: "x.json")
    post backup_path, params: { file: }
    expect(flash[:alert]).to eq("Die Datei ist kein gültiges JSON.")
  end

  it "refuses files over 10 MB" do
    file = Rack::Test::UploadedFile.new(StringIO.new(" " * (10.megabytes + 1)), "application/json", original_filename: "x.json")
    post backup_path, params: { file: }
    expect(flash[:alert]).to eq("Die Datei ist größer als 10 MB.")
  end
end
