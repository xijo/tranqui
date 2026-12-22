require "rails_helper"

RSpec.describe "Study sessions" do
  let(:user) { create(:user) }
  let!(:card) { create(:card, user:, es: "el perro; el can", de: "der Hund", hint: "Tier", notes: "perro = Hund") }

  before { sign_in_as user }

  it "starts a session from the home button without changing the stored choice" do
    post study_sessions_path, params: { mode: "new", limit: 10 }
    session = user.study_sessions.last
    expect(response).to redirect_to(study_session_path(session))
    expect(session.queue).to match_array(card.review_item_ids)
    expect(user.reload.practice_preferences).to eq({})
  end

  it "starts a session from the free-practice form and stores the choice" do
    post study_sessions_path, params: { filter: { mode: "free", directions: [ "", "es_de" ], tags: [ "" ], limit: "10" } }
    expect(user.study_sessions.last.queue).to eq(card.review_items.where(direction: "es_de").ids)
    expect(user.reload.practice_filter.to_h).to eq("mode" => "free", "directions" => %w[es_de], "tags" => [], "limit" => 10)
  end

  it "goes back home when nothing matches" do
    post study_sessions_path, params: { filter: { mode: "free", directions: [ "" ], limit: "10" } }
    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to eq("Wähl mindestens eine Richtung.")

    post study_sessions_path, params: { mode: "weak" }
    expect(flash[:alert]).to eq("Keine passenden Karten.")
  end

  it "shows the current item with the expected answer and rating previews" do
    session = user.study_sessions.create!(mode: "free", queue: [ card.review_items.find_by!(direction: "es_de").id ])
    get study_session_path(session)

    body = response.parsed_body
    expect(body.at_css("[data-controller~=review] p.text-3xl").text).to eq("el perro · el can")
    expect(body.at_css("input[data-review-target=input]")["data-expected"]).to eq("der Hund")
    expect(body.at_css("[data-controller~=review]")["data-review-lang-value"]).to eq("de")
    intervals = body.css("button[name=rating] small").map(&:text)
    expect(intervals.first(3)).to eq([ "1 Min", "6 Min", "10 Min" ])
    expect(intervals.last).to match(/\A\d+ T\z/)
  end

  it "hides the Spanish text in listening sessions until the learner asks for it" do
    es_de = card.review_items.find_by!(direction: "es_de")
    session = user.study_sessions.create!(mode: "free", filter: { "directions" => %w[listen] }, queue: [ es_de.id ])
    get study_session_path(session)

    review = response.parsed_body.at_css("[data-controller~=review]")
    expect(review["data-speech-prompt-value"]).to eq("true")
    expect(review["data-speech-text-value"]).to eq("el perro, el can")
    expect(review.at_css("[data-speech-target=text]")).to have_attributes(text: "el perro · el can")
    expect(review.at_css("[data-speech-target=text]")["hidden"]).not_to be_nil
    expect(review.at_css("input[data-review-target=input]")["data-expected"]).to eq("der Hund")
    expect(review.text).to include("Hören → Deutsch")
  end

  it "reads answers aloud when the learner turned it on" do
    user.update!(speak_answers: true)
    session = user.study_sessions.create!(mode: "free", queue: card.review_item_ids.first(1))
    get study_session_path(session)
    review = response.parsed_body.at_css("[data-controller~=review]")
    expect([ review["data-speech-auto-value"], review["data-speech-prompt-value"] ]).to eq(%w[true false])
  end

  it "renders a verb table with one input per person" do
    table = create(:card, :conjugation, user:, es: "oír (presente): oigo|oyo, oyes, oye, oímos, -, oyen", de: "hören")
    session = user.study_sessions.create!(mode: "free", queue: table.review_item_ids)
    get study_session_path(session)

    review = response.parsed_body.at_css("[data-controller~=review]")
    expect(review["data-review-separator-value"]).to eq("|")
    expect(review.css("label").map(&:text)).to eq([ "yo", "tú", "él/ella", "nosotros", "ellos/ellas" ])
    expect(review.css("input[data-review-target=input]").map { it["data-expected"] }).to eq(%w[oigo|oyo oyes oye oímos oyen])
    expect(review.css("[data-review-target=gap] [data-match]").map(&:text)).to eq(%w[oigo oyes oye oímos oyen])
    expect(review.text).to include("Konjugation", "presente", "hören")
  end

  it "renders cloze gaps as inputs" do
    cloze = create(:card, :cloze, user:)
    session = user.study_sessions.create!(mode: "free", queue: cloze.review_item_ids)
    get study_session_path(session)
    expect(response.parsed_body.css("input[aria-label=Lücke]").map { it["data-expected"] }).to eq(%w[es está])
  end

  it "records a rating and shows the next item, then the summary" do
    items = card.review_items.order(:direction).to_a
    session = user.study_sessions.create!(mode: "free", queue: items.map(&:id))

    post study_session_reviews_path(session), params: { review_item_id: items[0].id, rating: 1, answer: "el gato", result: "wrong" }
    expect(response).to redirect_to(study_session_path(session))
    expect(session.reload.current_item).to eq(items[1])

    post study_session_reviews_path(session), params: { review_item_id: items[1].id, rating: 3, answer: "der Hund", result: "correct" }
    post study_session_reviews_path(session), params: { review_item_id: items[0].id, rating: 3, answer: "el perro", result: "correct" }
    follow_redirect!

    expect(response.parsed_body.at_css(".text-5xl").text.squish).to eq("2 / 3")
    expect(response.parsed_body.css("li").map(&:text)).to eq([ "el perro; el can — der Hund" ])
  end

  it "runs a complete session with a cloze card from the home button to the summary" do
    cloze = create(:card, :cloze, user:)
    allow(StudySession::Queue).to receive(:build).and_return([ cloze.review_items.sole.id, *card.review_item_ids ])
    post study_sessions_path, params: { mode: "new", limit: 10 }
    session = user.study_sessions.last
    rate = ->(item, rating, answer, result) do
      post study_session_reviews_path(session), params: { review_item_id: item.id, rating:, answer:, result: }
    end

    rate.(cloze.review_items.sole, 1, "es | esta", "accent")
    card.review_items.order(:direction).each { rate.(it, 3, "x", "correct") }
    get study_session_path(session)
    expect(response.parsed_body.css("input[aria-label=Lücke]").size).to eq(2)

    rate.(cloze.review_items.sole, 3, "es | está", "correct")
    follow_redirect!
    body = response.parsed_body
    expect(body.at_css(".text-5xl").text.squish).to eq("3 / 4")
    expect(body.css("li").map(&:text)).to eq([ "Ella es de Alemania y está en Madrid. — Sie ist aus Deutschland und ist in Madrid." ])
    expect(cloze.review_items.sole.review_logs.pluck(:rating, :result)).to eq([ [ 1, "accent" ], [ 3, "correct" ] ])
  end

  describe "user isolation" do
    let(:other) { create(:user) }
    let(:other_session) { other.study_sessions.create!(mode: "free", queue: create(:card, user: other).review_item_ids) }

    it "hides other users' sessions" do
      get study_session_path(other_session)
      expect(response).to have_http_status(:not_found)

      post study_session_reviews_path(other_session), params: { review_item_id: other_session.queue.first, rating: 3 }
      expect(response).to have_http_status(:not_found)
      expect(ReviewLog.count).to eq(0)
    end

    it "cannot review another user's item through an own session" do
      session = user.study_sessions.create!(mode: "free", queue: card.review_item_ids)
      post study_session_reviews_path(session), params: { review_item_id: other_session.queue.first, rating: 3 }
      expect(ReviewLog.count).to eq(0)
    end
  end
end
