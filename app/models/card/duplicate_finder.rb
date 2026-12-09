# A card is a duplicate when one of its ";"-alternatives equals an alternative of an existing card (case-insensitive).
class Card::DuplicateFinder
  def initialize(cards)
    @index = {}
    cards.pluck(:id, :es).each { |id, es| index(id, es) }
  end

  # Returns the id of the existing card, or nil.
  def find(es)
    Card.alternatives(es).lazy.filter_map { @index[it] }.first
  end

  def add(card)
    index(card.id, card.es)
  end

  private
    def index(id, es)
      Card.alternatives(es).each { @index[it] ||= id }
    end
end
