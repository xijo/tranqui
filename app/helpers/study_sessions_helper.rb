module StudySessionsHelper
  DIRECTION_LABELS = { "de_es" => "Deutsch → Spanisch", "es_de" => "Spanisch → Deutsch", "cloze" => "Lückentext", "conjugation" => "Konjugation", "listen" => "Hören → Deutsch" }.freeze
  MODE_LABELS = { "free" => "Zufällig", "weak" => "Schwache", "new" => "Neue", "due" => "Fällige" }.freeze
  RATING_LABELS = { 1 => "Nochmal", 2 => "Schwer", 3 => "Gut", 4 => "Leicht" }.freeze
  RATING_COLORS = { 1 => "text-error", 2 => "text-warning", 3 => "text-success", 4 => "text-info" }.freeze

  # Time until due, as on the prototype's rating buttons: "<1 Min", "6 Min", "3 Std", "4 T", "1,5 Mon", "2 J".
  def interval_label(due, now = Time.current)
    minutes = (due - now) / 60.0
    return "<1 Min" if minutes < 1
    return "#{minutes.round} Min" if minutes < 60
    hours = minutes / 60
    return "#{hours.round} Std" if hours < 24
    days = hours / 24
    return "#{days.round} T" if days < 30
    return "#{one_decimal(days / 30)} Mon" if days < 365
    "#{one_decimal(days / 365)} J"
  end

  # "el coche; el carro" -> "el coche · el carro"
  def join_alternatives(text)
    text.split(";").map(&:strip).compact_blank.join(" · ")
  end

  private
    def one_decimal(value)
      number_with_precision(value, precision: 1, strip_insignificant_zeros: true, separator: ",")
    end
end
