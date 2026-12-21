class DeleteCardTool < ApplicationTool
  tool_name "delete_card"
  title "Karte löschen"
  description "Löscht eine Karte inklusive Lernfortschritt."
  input_schema(properties: { id: { type: "integer" } }, required: %w[id])
  annotations(destructive_hint: true)

  def self.call(id:, server_context:)
    card = server_context[:user].cards.find_by(id:)
    return not_found(id) unless card

    card.destroy!
    json(deleted: card.slice(:id, :es, :de))
  end
end
