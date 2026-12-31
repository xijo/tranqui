require "rails_helper"

RSpec.describe "Progress" do
  let(:user) { create(:user) }

  def body = response.parsed_body

  it "redirects to the login when signed out" do
    get progress_path
    expect(response).to redirect_to(new_session_path)
  end

  it "shows the overall status, the lessons last practiced first and the weeks" do
    practiced = create(:lesson, user:, title: "Kapitel 2")
    create(:lesson, user:, title: "Kapitel 1", position: 0)
    card = create(:card, user:, directions: %w[de_es])
    practiced.add_cards([ card ])
    card.review_items.first.review!(3)
    create(:card, user:, es: "la luna")

    sign_in_as user
    get progress_path

    expect(response).to have_http_status(:ok)
    expect(body.text).to include("2 Karten insgesamt")
    expect(body.css("li[id^=lesson_] .font-semibold").map(&:text)).to eq([ "Kapitel 2", "Kapitel 1" ])
    expect(body.at_css("table caption").text).to eq("Wiederholungen pro Woche")
    expect(body.css("table").first.css("td").map(&:text).last).to eq("1")
  end

  it "stays calm without any practice" do
    sign_in_as user
    get progress_path
    expect(body.text).to include("Noch keine Karten.", "In den letzten 12 Wochen wurde nicht geübt.")
  end

  it "only shows the user's own cards, lessons and reviews" do
    other = create(:user)
    lesson = create(:lesson, user: other, title: "Geheim")
    card = create(:card, user: other)
    lesson.add_cards([ card ])
    card.review_items.first.review!(3)

    sign_in_as user
    get progress_path
    expect(body.text).not_to include("Geheim")
    expect(body.text).to include("Noch keine Karten.", "nicht geübt")
  end

  it "is linked from the home page once there are cards" do
    create(:card, user:)
    sign_in_as user
    get root_path
    expect(body.at_css("a[href='#{progress_path}']").text).to eq("Fortschritt →")
  end
end
