require "rails_helper"

RSpec.describe "Shared lessons" do
  let(:author) { create(:user) }
  let(:subscriber) { create(:user) }
  let(:lesson) { create(:lesson, user: author, title: "Kapitel 3", description: "Familie") }

  def body = response.parsed_body

  before { lesson.add_cards(create_list(:card, 1, user: author, es: "el hermano", de: "der Bruder")) }

  it "shares and unshares a lesson from its page" do
    sign_in_as author
    post lesson_share_path(lesson)
    expect(response).to redirect_to(lesson_path(lesson, anchor: "teilen"))
    token = lesson.reload.share_token
    get lesson_path(lesson)
    expect(body.at_css("input[readonly]")["value"]).to eq(shared_lesson_url(token))

    delete lesson_share_path(lesson)
    expect(lesson.reload).not_to be_shared
    get shared_lesson_path(token)
    expect(response).to have_http_status(:not_found)
  end

  it "shows a preview to signed-out visitors and brings them back after signing in" do
    lesson.share!
    get shared_lesson_path(lesson.share_token)
    expect(response).to have_http_status(:ok)
    expect(body.text).to include("Kapitel 3", "Familie", "1 Karte", "el hermano", "der Bruder")
    expect(body.at_css("a.btn-primary").text).to eq("Anmelden zum Abonnieren")

    sign_in_as subscriber
    expect(response).to redirect_to(shared_lesson_url(lesson.share_token))
  end

  it "subscribes a signed-in user and shows the subscription afterwards" do
    lesson.share!
    sign_in_as subscriber
    post shared_lesson_subscription_path(lesson.share_token)

    copy = subscriber.lessons.sole
    expect(response).to redirect_to(lesson_path(copy))
    follow_redirect!
    expect(body.text).to include("Abonniert.", "el hermano")
    expect(body.at_css("#teilen")).to be_nil

    get shared_lesson_path(lesson.share_token)
    expect(body.text).to include("schon abonniert")
  end

  it "syncs a subscribed lesson when it is opened and the last sync is old" do
    lesson.share!
    copy = SubscribeToLesson.call(user: subscriber, share_token: lesson.share_token).lesson
    lesson.add_cards([ create(:card, user: author, es: "la hermana") ])
    sign_in_as subscriber

    get lesson_path(copy)
    expect(body.text).not_to include("la hermana")
    copy.update!(synced_at: 11.minutes.ago)
    get lesson_path(copy)
    expect(body.text).to include("la hermana")

    lesson.unshare!
    get lesson_path(copy)
    expect(body.text).to include("wird nicht mehr aktualisiert")
  end

  it "takes removed cards back in" do
    lesson.share!
    copy = SubscribeToLesson.call(user: subscriber, share_token: lesson.share_token).lesson
    card = copy.cards.sole
    sign_in_as subscriber

    patch card_path(card), params: { card: { lesson_ids: [ "" ] } }, headers: { "Accept" => "text/vnd.turbo-stream.html" }
    get lesson_path(copy)
    expect(body.text).to include("1 Karte der Quelle hast du herausgenommen.")

    delete lesson_exclusions_path(copy)
    expect(copy.reload.cards).to eq([ card ])
    expect(copy.exclusions).to be_empty
  end

  it "doesn't let the author subscribe to their own lesson" do
    lesson.share!
    sign_in_as author
    get shared_lesson_path(lesson.share_token)
    expect(body.text).to include("deine eigene Lektion")
    post shared_lesson_subscription_path(lesson.share_token)
    expect(flash[:alert]).to eq("Das ist deine eigene Lektion.")
    expect(author.lessons.count).to eq(1)
  end

  it "lists only listed lessons of other users, for signed-in users" do
    lesson.share!
    lesson.list!
    create(:lesson, user: author, title: "Nur Link").share!
    create(:lesson, user: author, title: "Privat")
    create(:lesson, user: subscriber, title: "Meine").tap { it.share!; it.list! }

    get shared_lessons_path
    expect(response).to redirect_to(new_session_path)

    sign_in_as subscriber
    get shared_lessons_path
    expect(body.css("li .font-semibold").map(&:text)).to eq([ "Kapitel 3" ])
    expect(body.at_css("li a")["href"]).to eq(shared_lesson_path(lesson.share_token))
    expect(body.at_css("li").text).to include("1 Karte")
    expect(body.at_css("li").text).not_to include("abonniert")

    SubscribeToLesson.call(user: subscriber, share_token: lesson.share_token)
    get shared_lessons_path
    expect(body.at_css("li").text).to include("1 Karte · abonniert")
  end

  it "puts a shared lesson into the list and takes it out, keeping the link" do
    sign_in_as author
    post lesson_listing_path(lesson)
    expect(lesson.reload).not_to be_listed

    lesson.share!
    post lesson_listing_path(lesson)
    expect(lesson.reload).to be_listed
    get lesson_path(lesson)
    expect(body.css("#teilen button").map(&:text)).to include("Aus der Liste nehmen")

    delete lesson_listing_path(lesson)
    expect(lesson.reload).not_to be_listed
    expect(lesson).to be_shared

    lesson.list!
    delete lesson_share_path(lesson)
    lesson.reload.share!
    expect(lesson).not_to be_listed
  end

  it "answers 404 for unknown tokens and other users' share buttons" do
    get shared_lesson_path("nope")
    expect(response).to have_http_status(:not_found)

    sign_in_as subscriber
    post shared_lesson_subscription_path("nope")
    expect(response).to have_http_status(:not_found)
    post lesson_share_path(lesson)
    expect(response).to have_http_status(:not_found)
    post lesson_listing_path(lesson)
    expect(response).to have_http_status(:not_found)
    expect(lesson.reload).not_to be_shared
  end
end
