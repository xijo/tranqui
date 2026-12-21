require "rails_helper"

RSpec.describe "API tokens" do
  let(:user) { create(:user) }

  before { sign_in_as user }

  it "creates a token and shows it once with the MCP config JSON and the secret URL" do
    post api_tokens_path, params: { api_token: { name: "Laptop" } }, headers: { "Accept" => "text/vnd.turbo-stream.html" }

    api_token = user.api_tokens.sole
    html = Nokogiri::HTML(response.body)
    plain = html.at_css("input[aria-label=Token]")["value"]
    expect(plain).to start_with("tq_")
    expect(JSON.parse(html.at_css("textarea[readonly]").text)).to eq("mcpServers" => {
      "tranqui" => { "type" => "http", "url" => "http://www.example.com/mcp", "headers" => { "Authorization" => "Bearer #{plain}" } }
    })
    expect(html.css("input[readonly]").map { it["value"] }.last).to eq("http://www.example.com/mcp/t/#{plain}")

    get settings_path
    expect(response.body).not_to include(plain)
    expect(response.parsed_body.css("#api_tokens li p").map { it.text.squish }).to eq([ "Laptop", "noch nie benutzt" ])
    expect(ApiToken.authenticate(plain)).to eq(api_token)
  end

  it "shows errors for a blank name" do
    post api_tokens_path, params: { api_token: { name: "" } }, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    expect(response).to have_http_status(:unprocessable_content)
    expect(Nokogiri::HTML(response.body).at_css("[role=alert]").text).to eq("Name muss ausgefüllt werden")
  end

  it "revokes own tokens only" do
    own = create(:api_token, user:)
    other = create(:api_token)

    delete api_token_path(other)
    expect(response).to have_http_status(:not_found)
    delete api_token_path(own)
    expect(ApiToken.pluck(:id)).to eq([ other.id ])
  end
end
