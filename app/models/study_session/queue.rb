# Picks and orders the review items for a new study session, following session() in the prototype.
class StudySession::Queue
  def self.build(user, filter, now: Time.current)
    new(user, filter, now).item_ids
  end

  def initialize(user, filter, now)
    @user = user
    @filter = filter
    @now = now
  end

  def item_ids
    spread_siblings(pick.shuffle).map(&:id)
  end

  private
    def pick
      case @filter.mode
      when "due"
        due = scope.due_by(@now).order(:due).limit(@filter.limit).to_a
        room = [ PracticeFilter::NEW_LIMIT, @filter.limit - due.size ].min
        room.positive? ? due + unseen.limit(room) : due
      when "new"
        unseen.limit(@filter.limit).to_a
      when "weak"
        scope.where(reps: 1..).order(lapses: :desc, difficulty: :desc, stability: :asc).limit(@filter.limit).to_a
      else
        scope.order("RANDOM()").limit(@filter.limit).to_a
      end
    end

    def scope
      @user.review_items.active.where(direction: @filter.item_directions).merge(Card.tagged_with_all(@filter.tags)).merge(Card.in_lesson(@filter.lesson_id))
    end

    def unseen
      scope.unseen.order(:card_id, :direction)
    end

    # Both directions of a card must not follow each other directly. Takes the next item of another card. When only
    # siblings of the last item are left, inserts one where neither neighbour belongs to the same card.
    def spread_siblings(items)
      pool = items.dup
      result = []
      until pool.empty?
        if (index = pool.index { it.card_id != result.last&.card_id })
          result << pool.delete_at(index)
        else
          item = pool.shift
          gap = (0...result.size).find { |p| (p.zero? || result[p - 1].card_id != item.card_id) && result[p].card_id != item.card_id }
          gap ? result.insert(gap, item) : result << item
        end
      end
      result
    end
end
