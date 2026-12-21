# Parses quick-import text: one card per line, "spanisch = deutsch | hinweis".
# Only the first "=" separates, " | " with spaces splits off the hint, lines starting with "#" are comments.
# app/javascript/controllers/quick_import_controller.js mirrors these rules for the live preview.
class QuickImport
  Line = Data.define(:text, :entry, :error)

  def self.parse(text)
    text.to_s.lines.map(&:strip).reject { it.empty? || it.start_with?("#") }.map { parse_line(it) }
  end

  def self.parse_line(text)
    return Line.new(text:, entry: nil, error: "kein =") unless text.include?("=")

    es, rest = text.split("=", 2).map(&:strip)
    de, hint = rest.split(/\s\|\s/).map(&:strip)
    return Line.new(text:, entry: nil, error: "Seite fehlt") if es.blank? || de.blank?

    Line.new(text:, entry: { es:, de:, hint: hint.presence }.compact, error: nil)
  end
end
