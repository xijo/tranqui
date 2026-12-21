# Stateless MCP endpoint (Streamable HTTP, JSON responses, POST only). Authenticates with an API token,
# either as "Authorization: Bearer <token>" on /mcp or as the secret URL /mcp/t/<token>.
class McpController < ActionController::API
  include ActionController::HttpAuthentication::Token::ControllerMethods

  rate_limit to: 120, within: 1.minute, only: :create, with: -> { render json: { error: "rate limited" }, status: :too_many_requests }
  before_action :authenticate, only: :create

  def create
    status, headers, body = transport.handle_request(request)
    render json: body.first, status:, headers:
  end

  def method_not_allowed
    response.headers["Allow"] = "POST"
    render json: { error: "method not allowed" }, status: :method_not_allowed
  end

  private
    # McpTokenPathFilter puts the token of the secret URL into the env. An unknown secret URL does not exist.
    def authenticate
      if (secret = request.env[McpTokenPathFilter::ENV_KEY])
        @api_token = ApiToken.authenticate(secret)
        head :not_found unless @api_token
      else
        @api_token = authenticate_with_http_token { |token| ApiToken.authenticate(token) }
        unless @api_token
          response.headers["WWW-Authenticate"] = "Bearer"
          render json: { error: "unauthorized" }, status: :unauthorized
        end
      end
    end

    # The SDK's DNS rebinding check only allows loopback hosts. Rails host authorization covers this, and the
    # endpoint uses tokens, never cookies.
    def transport
      MCP::Server::Transports::StreamableHTTPTransport.new(McpServer.build(@api_token.user),
        stateless: true, enable_json_response: true, serve_subscriptions_listen: false, dns_rebinding_protection: false)
    end
end
