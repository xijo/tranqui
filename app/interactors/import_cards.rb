# Creates many cards for one user and skips duplicates. Used by quick import, JSON import and MCP.
#
# In:  user, entries (hashes with es, de, and optional hint, notes, tags, directions)
# Out: created (cards), skipped ([{ es:, existing_id: }]), invalid ([{ es:, errors: }])
class ImportCards
  include Interactor

  ATTRIBUTES = %i[es de hint notes].freeze

  def call
    finder = Card::DuplicateFinder.new(context.user.cards)
    context.created, context.skipped, context.invalid = [], [], []

    Card.transaction do
      context.entries.each { import(it.to_h.symbolize_keys, finder) }
    end
  end

  private
    def import(entry, finder)
      if (existing_id = finder.find(entry[:es]))
        context.skipped << { es: entry[:es].to_s.strip, existing_id: existing_id }
        return
      end

      card = context.user.cards.new(entry.slice(*ATTRIBUTES))
      card.tag_names = entry[:tags] if entry.key?(:tags)
      card.directions = entry[:directions] if entry[:directions].present?
      if card.save
        context.created << card
        finder.add(card)
      else
        context.invalid << { es: entry[:es], errors: card.errors.full_messages }
      end
    end
end
