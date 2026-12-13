require "rails_helper"

RSpec.describe Card::DuplicateFinder do
  it "finds a card by any alternative, case-insensitive" do
    card = create(:card, es: "el coche; el carro")
    finder = described_class.new(card.user.cards)
    expect(finder.find("El Carro")).to eq(card.id)
    expect(finder.find("la moto; el coche")).to eq(card.id)
    expect(finder.find("la moto")).to be_nil
  end
end
