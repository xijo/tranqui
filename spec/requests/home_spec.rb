require "rails_helper"

RSpec.describe "Home" do
  let(:user) { create(:user) }

  def body = response.parsed_body

  it "redirects to the login when signed out" do
    get root_path
    expect(response).to redirect_to(new_session_path)
  end

  it "shows the tiles and offers due items first" do
    card = create(:card, user:, tag_names: %w[lektion-1])
    card.review_items.first.update!(state: Scheduler::State::REVIEW, reps: 1, due: 1.hour.ago)
    sign_in_as user
    get root_path

    expect(body.css(".stat-value").map(&:text)).to eq(%w[1 1 0])
    expect(body.at_css("button.btn-primary").text).to eq("Fällige üben · 1")
  end

  it "offers new cards when nothing is due" do
    create(:card, user:)
    sign_in_as user
    get root_path
    expect(body.at_css("button.btn-primary").text).to eq("Neue lernen · 2")
  end

  it "stays calm when nothing is due or new" do
    create(:card, user:).review_items.each { it.update!(state: Scheduler::State::REVIEW, reps: 1, due: 1.day.from_now) }
    sign_in_as user
    get root_path
    expect(body.text).to include("Nichts fällig.")
  end

  it "shows the free-practice form with the user's last choice and own tags only" do
    create(:card, user:, tag_names: %w[lektion-1])
    create(:card, tag_names: %w[fremd])
    user.update!(practice_preferences: { mode: "weak", directions: %w[cloze], tags: [], limit: 50 })
    sign_in_as user
    get root_path

    expect(body.css("input[name='filter[tags][]'][aria-label]").map { it["aria-label"] }).to eq([ "lektion-1 1" ])
    expect(body.at_css("input[name='filter[mode]'][checked]")["value"]).to eq("weak")
    expect(body.css("input[name='filter[directions][]'][checked]").map { it["value"] }).to eq(%w[cloze])
    expect(body.at_css("input[name='filter[limit]'][checked]")["value"]).to eq("50")
  end
end
