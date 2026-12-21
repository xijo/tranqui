# Base for the MCP tools. server_context[:user] is the owner of the API token; every query goes through it.
class ApplicationTool < MCP::Tool
  DIRECTIONS_SCHEMA = { type: "array", items: { type: "string", enum: Card::VOCAB_DIRECTIONS } }.freeze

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

      def card_json(card, items: false)
        json = card.slice(:id, :kind, :es, :de, :hint, :notes).merge(tags: card.tag_names, suspended: card.suspended,
          created_at: card.created_at.iso8601, updated_at: card.updated_at.iso8601)
        json[:items] = card.review_items.sort_by(&:direction).map { item_json(it) } if items
        json
      end

      def item_json(item)
        { id: item.id, dir: item.direction, due: item.due.iso8601, state: Scheduler::State::NAMES[item.state], reps: item.reps,
          lapses: item.lapses, stability: item.stability.round(2), difficulty: item.difficulty.round(2) }
      end
  end
end
