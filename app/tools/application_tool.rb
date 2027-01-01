# Base for the MCP tools. server_context[:user] is the owner of the API token; every query goes through it.
class ApplicationTool < MCP::Tool
  DIRECTIONS_SCHEMA = { type: "array", items: { type: "string", enum: Card::VOCAB_DIRECTIONS } }.freeze
  LESSON_SCHEMA = { type: %w[integer string], description: "Lektion für alle Karten: id oder genauer Titel (siehe list_lessons). " \
    "Ein unbekannter Titel legt die Lektion an. Übersprungene Duplikate werden der Lektion trotzdem zugeordnet." }.freeze
  CARD_IDS_SCHEMA = { type: "array", minItems: 1, maxItems: 500, items: { type: "integer" } }.freeze

  class << self
    private
      def json(data)
        MCP::Tool::Response.new([ { type: "text", text: JSON.pretty_generate(data) } ])
      end

      def error(text)
        MCP::Tool::Response.new([ { type: "text", text: } ], error: true)
      end

      def not_found(id)
        error("Karte #{id} nicht gefunden")
      end

      def lesson_not_found(ref)
        error("Lektion #{ref} nicht gefunden")
      end

      # A lesson by id, or by title (with create: a missing title becomes a new lesson). nil when not found.
      def find_lesson(user, ref, create: false)
        return user.lessons.find_by(id: ref) if ref.is_a?(Integer)

        title = ref.to_s.strip
        user.lessons.find_by(title:) || (CreateLesson.call(user:, attributes: { title: }).lesson if create && title.present?)
      end

      # Runs ImportCards for add_cards and add_conjugations. lesson: an id or title from the arguments, or nil.
      def import(user, entries, lesson: nil)
        if lesson
          target = find_lesson(user, lesson, create: true)
          return lesson_not_found(lesson) unless target&.persisted?
        end

        result = ImportCards.call(user:, entries:, lesson: target)
        data = {
          created: result.created.map { it.slice(:id, :kind, :es, :de).merge(tags: it.tag_names) },
          skipped_duplicates: result.skipped
        }
        if target
          data[:lesson] = target.slice(:id, :title)
          data[:assigned_existing] = result.skipped.pluck(:existing_id).uniq
        end
        data[:invalid] = result.invalid if result.invalid.any?
        json(data)
      end

      def card_json(card, items: false)
        json = card.slice(:id, :kind, :es, :de, :hint, :notes).merge(tags: card.tag_names, lessons: card.lessons.map(&:title).sort,
          suspended: card.suspended,
          created_at: card.created_at.iso8601, updated_at: card.updated_at.iso8601)
        json[:items] = card.review_items.sort_by(&:direction).map { item_json(it) } if items
        json
      end

      def lesson_json(lesson, last_reviewed_at: lesson.last_reviewed_at)
        status = lesson.status
        lesson.slice(:id, :title, :description).merge(cards: lesson.lesson_cards.size,
          status: { new: status.new, learning: status.learning, secure: status.secure },
          last_reviewed_at: last_reviewed_at&.iso8601, shared: lesson.shared?, listed: lesson.listed?, subscribed: lesson.subscribed?)
      end

      def item_json(item)
        { id: item.id, dir: item.direction, due: item.due.iso8601, state: Scheduler::State::NAMES[item.state], reps: item.reps,
          lapses: item.lapses, stability: item.stability.round(2), difficulty: item.difficulty.round(2) }
      end
  end
end
