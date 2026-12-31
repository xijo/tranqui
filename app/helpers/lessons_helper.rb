module LessonsHelper
  STATUS_LABELS = { new: "neu", learning: "im Lernen", secure: "sicher" }.freeze
  # Literal class names, so Tailwind finds them when scanning this file.
  STATUS_FILLS = { new: "fill-base-300", learning: "fill-warning", secure: "fill-success" }.freeze
  STATUS_DOTS = { new: "bg-base-300", learning: "bg-warning", secure: "bg-success" }.freeze

  # "heute", "gestern", "vor 3 Tagen", "am 2.12." or "am 2.12.2025"
  def practiced_label(time, now = Time.current)
    days = (now.to_date - time.to_date).to_i
    case days
    when 0 then "heute"
    when 1 then "gestern"
    when 2..6 then "vor #{days} Tagen"
    else time.year == now.year ? "am #{time.strftime("%-d.%-m.")}" : "am #{time.strftime("%-d.%-m.%Y")}"
    end
  end
end
