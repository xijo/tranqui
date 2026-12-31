# Brings a subscribed lesson up to date with its source lesson:
# - A source card without a local copy gets one (without tags, they stay the author's), unless the subscriber already
#   has the same card: then that card joins the lesson and stays the subscriber's own.
# - A copy that wasn't edited locally takes over es, de, hint, notes and the directions. Progress stays.
# - A card that left the source lesson leaves the local lesson. The card and its progress stay.
# - A card the subscriber took out of the lesson (LessonExclusion) stays out.
# Does nothing when the source was deleted or isn't shared anymore. Reads another user's cards, but only those of a
# lesson the subscriber follows and that is still shared.
#
# In:  lesson
class SyncLesson
  include Interactor

  def call
    @lesson = context.lesson
    return unless @lesson.following?

    Lesson.transaction do
      sources = @lesson.source_lesson.cards.includes(:review_items).order("lesson_cards.id").to_a
      memberships = @lesson.lesson_cards.where.not(source_card_id: nil).index_by(&:source_card_id)
      excluded = @lesson.exclusions.pluck(:source_card_id).to_set
      copies = @lesson.user.cards.includes(:review_items).where(source_card_id: sources.map(&:id)).index_by(&:source_card_id)

      sources.each do |source|
        card = copies[source.id]
        update_copy(card, source) if card && card.edited_locally_at.nil?
        next if memberships.key?(source.id) || excluded.include?(source.id)

        card ||= duplicate_of(source) || copy(source)
        @lesson.lesson_cards.find_or_initialize_by(card:).update!(source_card_id: source.id)
      end

      @lesson.lesson_cards.where.not(source_card_id: nil).where.not(source_card_id: sources.map(&:id)).delete_all
      @lesson.update!(synced_at: Time.current)
    end
  end

  private
    def content(source)
      attributes = source.slice(:es, :de, :hint, :notes)
      source.vocab? ? attributes.merge(directions: source.directions) : attributes
    end

    def update_copy(card, source)
      card.syncing = true
      card.update!(content(source))
    end

    def duplicate_of(source)
      @finder ||= Card::DuplicateFinder.new(Card.where(user_id: @lesson.user_id))
      id = @finder.find(source.es)
      @lesson.user.cards.find(id) if id
    end

    def copy(source)
      @lesson.user.cards.create!(content(source).merge(source_card: source)).tap { @finder&.add(it) }
    end
end
