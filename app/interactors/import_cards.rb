# Creates many cards for one user and skips duplicates. Used by quick import, JSON import and MCP.
#
# In:  user, entries (hashes with es, de, and optional hint, notes, suspended, tags, directions,
#      review_items: [{ direction:, due:, stability:, … }] to restore learning progress)
# Out: created (cards), skipped ([{ es:, existing_id: }]), invalid ([{ es:, errors: }]);
#      fails and creates nothing when a review item state cannot be stored
class ImportCards
  include Interactor

  ATTRIBUTES = %i[es de hint notes suspended].freeze

  def call
    finder = Card::DuplicateFinder.new(context.user.cards)
    context.created, context.skipped, context.invalid = [], [], []

    Card.transaction do
      context.entries.each { import(it.to_h.symbolize_keys, finder) }
    end
  rescue ActiveRecord::StatementInvalid
    context.fail!(error: "Der Lernstand in der Datei ist ungültig.")
  end

  private
    def import(entry, finder)
      if (existing_id = finder.find(entry[:es]))
        context.skipped << { es: entry[:es].to_s.strip, existing_id: existing_id }
        return
      end

      card = context.user.cards.new(entry.slice(*ATTRIBUTES).compact)
      card.tag_names = entry[:tags] if entry.key?(:tags)
      card.directions = entry[:directions] if entry[:directions].present?
      if card.save
        restore_progress(card, entry[:review_items]) if entry[:review_items]
        context.created << card
        finder.add(card)
      else
        context.invalid << { es: entry[:es], errors: card.errors.full_messages }
      end
    end

    def restore_progress(card, states)
      items = card.review_items.index_by(&:direction)
      states.each do |state|
        state = state.to_h.stringify_keys
        items[state["direction"]]&.update!(state.slice(*Scheduler::State.members.map(&:to_s)))
      end
    end
end
