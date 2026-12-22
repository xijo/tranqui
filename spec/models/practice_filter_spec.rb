require "rails_helper"

RSpec.describe PracticeFilter do
  it "defaults to random practice of all directions, 20 items" do
    expect(described_class.new.to_h).to eq("mode" => "free", "directions" => %w[de_es es_de cloze conjugation], "tags" => [], "limit" => 20)
  end

  it "keeps known directions and normalizes tags" do
    filter = described_class.parse(directions: [ "cloze", "nope", "" ], tags: [ "Lektion 1", "", "lektion-1" ], limit: "50")
    expect([ filter.directions, filter.tags, filter.limit ]).to eq([ %w[cloze], %w[lektion-1], 50 ])
  end

  it "quizzes es_de items by ear when listening is chosen" do
    filter = described_class.parse(directions: %w[es_de listen cloze])
    expect([ filter.listen?, filter.item_directions ]).to eq([ true, %w[es_de cloze] ])
    expect(described_class.new.listen?).to be(false)
  end

  it "ignores unknown keys" do
    expect(described_class.parse("mode" => "due", "admin" => true).mode).to eq("due")
  end

  it "requires a known mode and at least one direction" do
    expect(described_class.new(mode: "cram")).not_to be_valid
    filter = described_class.new(directions: [])
    expect(filter).not_to be_valid
    expect(filter.errors.full_messages).to eq([ "Wähl mindestens eine Richtung." ])
  end
end
