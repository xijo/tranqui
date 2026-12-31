require "rails_helper"

RSpec.describe CreateLesson do
  let(:user) { create(:user) }

  it "creates a lesson" do
    result = described_class.call(user:, attributes: { title: "Kapitel 3", description: "Familie" })
    expect(result).to be_success
    expect(result.lesson).to have_attributes(title: "Kapitel 3", description: "Familie", user:)
  end

  it "takes the cards and name of a tag, which stays" do
    card = create(:card, user:, tag_names: "lektion-1")
    create(:card, user:, es: "el gato")
    result = described_class.call(user:, attributes: {}, tag: "Lektion 1")
    expect(result.lesson.title).to eq("lektion-1")
    expect(result.lesson.cards).to eq([ card ])
    expect(card.reload.tag_names).to eq(%w[lektion-1])
  end

  it "fails for an unknown tag, another user's tag or a taken title" do
    create(:card, tag_names: "fremd")
    expect(described_class.call(user:, attributes: {}, tag: "fremd").error).to eq("Unbekannter Tag.")

    create(:lesson, user:, title: "Kapitel 1")
    result = described_class.call(user:, attributes: { title: "Kapitel 1" })
    expect(result).to be_failure
    expect(result.error).to include("gibt es schon")
  end
end
