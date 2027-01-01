require "rails_helper"

RSpec.describe "Lessons" do
  let(:user) { create(:user) }
  let(:turbo) { { "Accept" => "text/vnd.turbo-stream.html" } }

  before { sign_in_as user }

  it "creates, shows, edits and deletes a lesson, keeping its cards" do
    get lessons_path
    expect(response.body).to include("Noch keine Lektionen")

    post lessons_path, params: { lesson: { title: "Kapitel 3", description: "Familie" } }
    lesson = user.lessons.last
    expect(response).to redirect_to(lesson_path(lesson))

    card = create(:card, user:)
    lesson.add_cards([ card ])
    get lesson_path(lesson)
    expect(response.body).to include("Kapitel 3", "Familie", "1 Karte", "1 neu", "Neue lernen · 2", "el perro")

    patch lesson_path(lesson), params: { lesson: { title: "" } }
    expect(response).to have_http_status(:unprocessable_content)
    patch lesson_path(lesson), params: { lesson: { title: "Kapitel 4" } }
    expect(lesson.reload.title).to eq("Kapitel 4")

    delete lesson_path(lesson)
    expect(response).to redirect_to(lessons_path)
    expect(user.lessons).to be_empty
    expect(card.reload).to be_persisted
  end

  it "shows an error for a taken title" do
    create(:lesson, user:, title: "Kapitel 1")
    post lessons_path, params: { lesson: { title: "Kapitel 1" } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("gibt es schon")
  end

  it "creates a lesson from a tag and lists it with its status and order" do
    create(:card, user:, tag_names: "lektion-1")
    post lessons_path, params: { tag: "lektion-1" }
    expect(user.lessons.last.cards.size).to eq(1)

    post lessons_path, params: { tag: "lektion-1" }
    expect(response).to redirect_to(lessons_path)
    expect(flash[:alert]).to include("gibt es schon")

    second = create(:lesson, user:, title: "Por y para")
    patch move_lesson_path(second, direction: "up")
    get lessons_path
    expect(response.body.index("Por y para")).to be < response.body.index("lektion-1")
    expect(response.parsed_body.at_css("svg[role=img]")["aria-label"]).to eq("1 neu, 0 im Lernen, 0 sicher")
  end

  it "offers practice on each lesson card: due first, then new, nothing when done" do
    due = create(:lesson, user:, title: "Fällig")
    fresh = create(:lesson, user:, title: "Neu")
    create(:lesson, user:, title: "Leer")
    card = create(:card, user:, es: "el sol", directions: %w[de_es])
    card.review_items.first.update!(state: Scheduler::State::REVIEW, reps: 1, due: 1.hour.ago)
    due.add_cards([ card ])
    fresh.add_cards([ create(:card, user:, es: "la luna") ])

    get lessons_path
    buttons = response.parsed_body.css("li[id^=lesson_]").to_h { [ it.at_css(".font-semibold").text, it.css("form[action='#{study_sessions_path}'] button").map(&:text) ] }
    expect(buttons).to eq("Fällig" => [ "Fällige üben · 1" ], "Neu" => [ "Neue lernen · 2" ], "Leer" => [])
    form = response.parsed_body.at_css("li##{ActionView::RecordIdentifier.dom_id(due)} form[action='#{study_sessions_path}']")
    expect(form.at_css("input[name=lesson_id]")["value"]).to eq(due.id.to_s)
    expect(form.at_css("input[name=mode]")["value"]).to eq("due")
  end

  it "practices only the cards of a lesson" do
    lesson = create(:lesson, user:)
    inside = create(:card, user:, es: "el sol")
    create(:card, user:, es: "la luna")
    lesson.add_cards([ inside ])

    post study_sessions_path, params: { mode: "new", limit: 10, lesson_id: lesson.id }
    expect(user.study_sessions.last.queue).to match_array(inside.review_item_ids)

    post study_sessions_path, params: { filter: { mode: "free", directions: %w[de_es], lesson_id: lesson.id, limit: "10" } }
    expect(user.study_sessions.last.queue).to eq(inside.review_items.where(direction: "de_es").ids)
    expect(user.reload.practice_filter.lesson_id).to eq(lesson.id)

    get root_path(lesson_id: lesson.id)
    expect(response.parsed_body.at_css("input[name='filter[lesson_id]'][value='#{lesson.id}']")["checked"]).to eq("checked")
  end

  it "offers to continue with the lesson practiced last" do
    lesson = create(:lesson, user:, title: "Kapitel 2")
    card = create(:card, user:)
    lesson.add_cards([ card ])
    card.review_items.first.review!(3)
    get root_path
    expect(response.body).to include("Weiter mit")
    expect(response.parsed_body.at_css("a[href='#{lesson_path(lesson)}']").text).to include("Kapitel 2")
  end

  it "puts quick imports into a lesson, duplicates included" do
    lesson = create(:lesson, user:, title: "Kapitel 5")
    known = create(:card, user:, es: "el perro")
    post quick_import_path, params: { text: "el perro = der Hund\nel gato = die Katze", lesson_id: lesson.id }
    expect(response).to redirect_to(new_quick_import_path(lesson_id: lesson.id))
    expect(flash[:notice]).to include("1 angelegt", "„Kapitel 5“")
    expect(lesson.cards.map(&:es)).to contain_exactly("el perro", "el gato")
    expect(known.lessons).to eq([ lesson ])
  end

  it "filters the card list and assigns lessons in the edit modal" do
    lesson = create(:lesson, user:, title: "Kapitel 1")
    card = create(:card, user:, es: "el sol")
    create(:card, user:, es: "la luna")

    patch card_path(card), params: { card: { es: "el sol", de: "die Sonne", lesson_ids: [ "", lesson.id ] } }, headers: turbo
    expect(card.reload.lessons).to eq([ lesson ])

    get cards_path(lesson_id: lesson.id)
    expect(response.body).to include("1 Karte", "el sol")
    expect(response.body).not_to include("la luna")

    get edit_card_path(card)
    expect(response.parsed_body.at_css("input[name='card[lesson_ids][]'][value='#{lesson.id}']")["checked"]).to eq("checked")

    patch card_path(card), params: { card: { lesson_ids: [ "" ] } }, headers: turbo
    expect(card.reload.lessons).to be_empty
  end

  it "exports and imports lesson titles" do
    lesson = create(:lesson, user:, title: "Kapitel 1")
    lesson.add_cards([ create(:card, user:) ])
    get backup_path(format: :json)
    json = response.body
    expect(JSON.parse(json)["cards"].first["lessons"]).to eq([ "Kapitel 1" ])

    other = create(:user)
    sign_in_as other
    post backup_path, params: { file: Rack::Test::UploadedFile.new(StringIO.new(json), "application/json", original_filename: "t.json") }
    expect(other.lessons.find_by!(title: "Kapitel 1").cards.map(&:es)).to eq([ "el perro" ])
  end

  it "keeps other users' lessons out of reach" do
    foreign = create(:lesson, title: "Fremd")
    foreign_card = create(:card, user: foreign.user, es: "el gato")
    foreign.add_cards([ foreign_card ])
    mine = create(:card, user:)

    get lessons_path
    expect(response.body).not_to include("Fremd")
    get lesson_path(foreign)
    expect(response).to have_http_status(:not_found)
    patch lesson_path(foreign), params: { lesson: { title: "Meins" } }
    expect(response).to have_http_status(:not_found)
    delete lesson_path(foreign)
    expect(response).to have_http_status(:not_found)
    expect(foreign.reload.title).to eq("Fremd")

    patch card_path(mine), params: { card: { lesson_ids: [ foreign.id ] } }, headers: turbo
    expect(foreign.cards.reload).to eq([ foreign_card ])

    post study_sessions_path, params: { mode: "free", lesson_id: foreign.id }
    expect(flash[:alert]).to eq("Keine passenden Karten.")

    post quick_import_path, params: { text: "la casa = das Haus", lesson_id: foreign.id }
    expect(foreign.cards.reload).to eq([ foreign_card ])
    expect(user.cards.find_by(es: "la casa").lessons).to be_empty
  end
end
