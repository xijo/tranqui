module McpHelpers
  MCP_HEADERS = { "Content-Type" => "application/json", "Accept" => "application/json, text/event-stream" }.freeze

  def mcp_request(method, params = {}, token: api_token.token, path: mcp_path, headers: { "Authorization" => "Bearer #{token}" })
    post path, params: { jsonrpc: "2.0", id: 1, method:, params: }.to_json, headers: MCP_HEADERS.merge(headers)
    response.parsed_body
  end

  # The parsed JSON of a successful tool call. For errors use mcp_request and read result.isError.
  # via: options for mcp_request, e.g. { path: mcp_secret_path(token:), headers: {} }
  def call_tool(name, via: {}, **arguments)
    result = mcp_request("tools/call", { name:, arguments: }, **via).fetch("result")
    raise "tool error: #{result["content"].first["text"]}" if result["isError"]

    JSON.parse(result["content"].first["text"])
  end
end

RSpec.configure do |config|
  config.include McpHelpers, type: :request
end
