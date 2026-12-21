module SettingsHelper
  # Client configuration in the mcpServers format of .mcp.json.
  def mcp_config_json(token)
    JSON.pretty_generate(mcpServers: { tranqui: { type: "http", url: mcp_url, headers: { Authorization: "Bearer #{token}" } } })
  end
end
