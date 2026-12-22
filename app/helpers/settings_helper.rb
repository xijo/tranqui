module SettingsHelper
  RHYTHM_LABELS = { "off" => "Aus", "daily" => "Täglich", "every_other_day" => "Jeden zweiten Tag", "weekdays" => "An bestimmten Tagen" }.freeze
  WEEKDAY_LABELS = { 1 => "Mo", 2 => "Di", 3 => "Mi", 4 => "Do", 5 => "Fr", 6 => "Sa", 0 => "So" }.freeze

  # Client configuration in the mcpServers format of .mcp.json.
  def mcp_config_json(token)
    JSON.pretty_generate(mcpServers: { tranqui: { type: "http", url: mcp_url, headers: { Authorization: "Bearer #{token}" } } })
  end
end
