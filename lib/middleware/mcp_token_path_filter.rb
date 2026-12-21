# Takes the API token out of the secret MCP URL (/mcp/t/<token>) before Rails logs the request path.
# The token moves to the Rack env, and the path becomes /mcp/t/[FILTERED].
class McpTokenPathFilter
  ENV_KEY = "tranqui.mcp_token"
  PATH = %r{\A/mcp/t/([^/]+)/?\z}

  def initialize(app)
    @app = app
  end

  def call(env)
    if (match = PATH.match(env["PATH_INFO"]))
      env[ENV_KEY] = Rack::Utils.unescape_path(match[1])
      env["PATH_INFO"] = "/mcp/t/[FILTERED]"
      env["REQUEST_URI"] = "/mcp/t/[FILTERED]"
    end
    @app.call(env)
  end
end
