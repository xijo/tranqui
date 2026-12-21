class ListTagsTool < ApplicationTool
  tool_name "list_tags"
  title "Tags auflisten"
  description "Alle Tags mit Anzahl Karten, plus Gesamtstatistik (fällig, neu, heute geübt)."
  annotations(read_only_hint: true)

  def self.call(server_context:)
    user = server_context[:user]
    tags = user.tags.joins(:card_tags).group(:id).order(:name).pluck(:name, Arel.sql("COUNT(*)")).map { |tag, count| { tag:, count: } }
    stats = PracticeStats.new(user)
    json(tags:, stats: { cards: user.cards.count, due: stats.due, new: stats.new, reviewed_today: stats.reviewed_today })
  end
end
