require "rails_helper"

RSpec.describe "PWA" do
  it "serves the manifest with the flag icons" do
    get pwa_manifest_path(format: :json)
    manifest = response.parsed_body
    expect(manifest).to include("name" => "Tranqui", "start_url" => "/", "display" => "standalone", "lang" => "de")
    expect(manifest["icons"].map { it["src"] }).to eq(%w[/icon.svg /icon-192.png /icon-512.png /icon-maskable-512.png])
    manifest["icons"].each { expect(Rails.public_path.join(it["src"].delete_prefix("/"))).to exist }
  end

  it "serves a service worker that caches assets and the offline page only" do
    get pwa_service_worker_path(format: :js)
    expect(response.media_type).to eq("text/javascript")
    expect(response.body).to match(/const CACHE = "tranqui-\h{12}"/)
    expect(response.body).to include('const OFFLINE = "/offline.html"', 'url.pathname.startsWith("/assets/")')
    expect(Rails.public_path.join("offline.html")).to exist
  end

  it "links the manifest and the touch icon without a session" do
    get new_session_path
    body = response.parsed_body
    expect(body.at_css("link[rel=manifest]")["href"]).to eq("/manifest.json")
    expect(body.at_css("link[rel=apple-touch-icon]")["href"]).to eq("/apple-touch-icon.png")
  end
end
