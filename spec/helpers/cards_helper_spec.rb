require "rails_helper"

RSpec.describe CardsHelper do
  it "underlines the first alternative of each gap" do
    expect(helper.cloze_display("Yo {{tengo|tenía}} <b>dos</b>.")).to eq("Yo <u>tengo</u> &lt;b&gt;dos&lt;/b&gt;.")
  end

  it "summarizes an import" do
    result = Interactor::Context.new(created: [ 1, 2 ], skipped: [ { es: "el perro" }, { es: "la casa" } ], invalid: [])
    expect(helper.import_summary(result)).to eq("2 angelegt, 2 Duplikate übersprungen: el perro, la casa.")
    result = Interactor::Context.new(created: [], skipped: [ { es: "el perro" } ], invalid: [ { es: "" } ])
    expect(helper.import_summary(result)).to eq("0 angelegt, 1 Duplikat übersprungen: el perro, 1 fehlerhaft: .")
    expect(helper.import_summary(Interactor::Context.new(created: [ 1 ], skipped: [], invalid: []))).to eq("1 angelegt.")
  end
end
