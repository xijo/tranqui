# Creates many cards for one user, skipping duplicates. Used by quick import, JSON import and MCP.
class Card::Import
  Result = Data.define(:created, :skipped, :invalid)

  ATTRIBUTES = %i[es de hint notes].freeze

  def initialize(user)
    @user = user
  end

  # entries: hashes with es, de, and optional hint, notes, tags, directions.
  def call(entries)
    finder = Card::DuplicateFinder.new(@user.cards)
    created, skipped, invalid = [], [], []

    Card.transaction do
      entries.each do |entry|
        entry = entry.to_h.symbolize_keys
        if (existing_id = finder.find(entry[:es]))
          skipped << { es: entry[:es].to_s.strip, existing_id: existing_id }
          next
        end

        card = @user.cards.new(entry.slice(*ATTRIBUTES))
        card.tag_names = entry[:tags] if entry.key?(:tags)
        card.directions = entry[:directions] if entry[:directions].present?
        if card.save
          created << card
          finder.add(card)
        else
          invalid << { es: entry[:es], errors: card.errors.full_messages }
        end
      end
    end

    Result.new(created:, skipped:, invalid:)
  end
end
