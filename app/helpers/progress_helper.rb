module ProgressHelper
  # "Woche ab 1.12."
  def week_label(week)
    "Woche ab #{week.starts_on.strftime("%-d.%-m.")}"
  end
end
