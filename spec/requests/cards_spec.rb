require "rails_helper"

RSpec.describe "Cards" do
  let(:user) { create(:user) }
  let(:stream) { { "Accept" => "text/vnd.turbo-stream.html" } }

  before { sign_in_as user }

  describe "list" do
    it "searches, filters by tags and shows cloze solutions underlined and paused cards greyed out" do
      create(:card, user:, es: "el perro", de: "der Hund", tag_names: "tiere")
      create(:card, :cloze, user:, tag_names: "tiere verben", suspended: true)
      create(:card, user:, es: "la casa", de: "das Haus", notes: "Hund im Haus")

      get cards_path(tags: [ "", "tiere" ])
      rows = response.parsed_body.css("a[id^=card_]")
      expect(rows.map { it.at_css("div").text }).to eq([ "Ella es de Alemania y está en Madrid.", "el perro" ])
      expect(rows.first.css("u").map(&:text)).to eq(%w[es está])
      expect(rows.first["class"]).to include("opacity-50")
      expect(response.parsed_body.at_css("#cards p").text).to eq("2 Karten")

      get cards_path(q: "hund")
      expect(response.parsed_body.css("a[id^=card_] div:first-child").map(&:text)).to eq([ "la casa", "el perro" ])

      get cards_path(q: "hund", tags: %w[tiere verben])
      expect(response.parsed_body.at_css("#cards p").text).to eq("0 Karten")
    end

    it "shows verb tables with their forms" do
      create(:card, :conjugation, user:)
      get cards_path
      row = response.parsed_body.at_css("a[id^=card_]")
      expect(row.at_css("div").text).to eq("tener (presente) · tengo, tienes, tiene, tenemos, tienen")
      expect(row.at_css(".badge").text).to eq("Konjugation")
    end

    it "pages with a link to the next page frame" do
      stub_const("CardsController::PER_PAGE", 2)
      cards = %w[uno dos tres].map { create(:card, user:, es: it) }

      get cards_path(q: "", page: 1)
      body = response.parsed_body
      expect(body.css("#cards_page_1 a[id^=card_]").size).to eq(2)
      expect(body.at_css("#cards_page_2 a")["href"]).to eq(cards_path(page: 2))

      get cards_path(page: 2), headers: { "Turbo-Frame" => "cards_page_2" }
      body = response.parsed_body
      expect(body.css("#cards_page_2 a[id^=card_]").map { it["id"] }).to eq([ "card_#{cards.first.id}" ])
      expect(body.at_css("#cards_page_3")).to be_nil
    end
  end

  describe "edit modal" do
    let(:card) { create(:card, user:, es: "el perro", de: "der Hund", tag_names: "tiere") }

    it "renders the form in the modal frame" do
      get edit_card_path(card), headers: { "Turbo-Frame" => "modal" }
      body = response.parsed_body
      expect(body.at_css("turbo-frame#modal dialog[data-controller=modal]")).to be_present
      expect(body.at_css("#card_tag_names")["value"]).to eq("tiere")
      expect(body.css("input[name='card[directions][]'][checked]").map { it["value"] }).to eq(%w[de_es es_de])
    end

    it "saves the card and replaces its row" do
      patch card_path(card), headers: stream, params: { card: { es: "el can", de: "der Hund", hint: "", notes: "Tier",
        tag_names: "Tiere A1", directions: [ "", "de_es" ] } }

      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include('<turbo-stream action="replace" target="modal">', %(target="card_#{card.id}"), "el can")
      expect(card.reload).to have_attributes(es: "el can", notes: "Tier", tag_names: %w[a1 tiere])
      expect(card.review_items.map(&:direction)).to eq(%w[de_es])
    end

    it "hints at a card that is often forgotten" do
      card.review_items.first.update!(lapses: 4, reps: 6, state: Scheduler::State::REVIEW)
      get edit_card_path(card), headers: { "Turbo-Frame" => "modal" }
      expect(response.parsed_body.at_css("[role=status]").text).to include("Oft vergessen")
    end

    it "shows errors in the modal" do
      patch card_path(card), headers: stream.merge("Turbo-Frame" => "modal"), params: { card: { es: "", directions: [ "" ] } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.css("[role=alert] li").map(&:text)).to eq([ "Spanisch muss ausgefüllt werden", "Richtungen braucht mindestens eine Richtung" ])
      expect(card.reload.es).to eq("el perro")
    end

    it "pauses, resumes and deletes" do
      patch card_path(card), headers: stream, params: { card: { suspended: "true" } }
      expect(card.reload).to be_suspended
      patch card_path(card), headers: stream, params: { card: { suspended: "false" } }
      expect(card.reload).not_to be_suspended

      delete card_path(card), headers: stream
      expect(response.body).to include(%(<turbo-stream action="remove" target="card_#{card.id}">))
      expect(Card.exists?(card.id)).to be(false)
    end

    it "continues the study session it was opened from" do
      session = user.study_sessions.create!(mode: "free", queue: [ *card.review_item_ids, *create(:card, user:, es: "la casa").review_item_ids ])
      get study_session_path(session)
      expect(response.parsed_body.at_css("a[title='Karte bearbeiten']")["href"]).to eq(edit_card_path(card, study_session_id: session.id))

      patch card_path(card, study_session_id: session.id), headers: stream, params: { card: { de: "der Köter" } }
      expect(response.body).to include(%(target="study_session_#{session.id}"), "der Köter")

      patch card_path(card, study_session_id: session.id), headers: stream, params: { card: { suspended: "true" } }
      expect(response.body).to include("la casa")
      expect(session.reload.position).to eq(2)
    end
  end

  describe "user isolation" do
    let(:other_card) { create(:card, es: "el gato") }

    it "lists only own cards and hides other users' cards and sessions" do
      create(:card, user:)
      other_card
      get cards_path
      expect(response.parsed_body.css("a[id^=card_]").map { it["id"] }).not_to include("card_#{other_card.id}")

      get edit_card_path(other_card)
      expect(response).to have_http_status(:not_found)
      patch card_path(other_card), params: { card: { es: "hackeado" } }
      expect(response).to have_http_status(:not_found)
      delete card_path(other_card)
      expect(response).to have_http_status(:not_found)
      expect(other_card.reload.es).to eq("el gato")

      own = create(:card, user:)
      other_session = other_card.user.study_sessions.create!(mode: "free", queue: other_card.review_item_ids)
      patch card_path(own, study_session_id: other_session.id), params: { card: { es: "x" } }
      expect(response).to have_http_status(:not_found)
    end
  end
end
