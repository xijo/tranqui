require "rails_helper"

RSpec.describe "MCP" do
  let(:user) { create(:user) }
  let(:api_token) { create(:api_token, user:) }

  describe "authentication" do
    it "accepts a bearer token on /mcp and lists the tools with the prototype's instructions" do
      body = mcp_request("initialize", { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: "rspec", version: "1" } })
      expect(body.dig("result", "instructions")).to start_with("Spanisch-Vokabeltrainer (Lernender: Deutsch-Muttersprachler, Niveau A1).")

      tools = mcp_request("tools/list").dig("result", "tools")
      expect(tools.map { it["name"] }).to eq(%w[add_cards add_conjugations search_cards list_tags get_weak_cards get_recent_mistakes update_card delete_card
        list_lessons create_lesson update_lesson delete_lesson add_to_lesson remove_from_lesson])
      add_cards = tools.first
      expect(add_cards.dig("inputSchema", "properties", "cards", "items", "properties", "es", "description")).to start_with("Spanische Seite.")
      expect(add_cards.dig("inputSchema", "properties", "cards", "maxItems")).to eq(200)
      expect(tools.find { it["name"] == "delete_card" }.dig("annotations", "destructiveHint")).to be(true)
      expect(api_token.reload.last_used_at).to be_present
    end

    it "accepts the secret URL and keeps the token out of the request path and params" do
      expect(call_tool("list_tags", via: { path: mcp_secret_path(token: api_token.token), headers: {} })).to include("tags" => [])
      expect(request.path).to eq("/mcp/t/[FILTERED]")
      expect(request.filtered_parameters.to_s).not_to include(api_token.token)
    end

    it "rejects missing and unknown tokens" do
      mcp_request("tools/list", headers: {})
      expect(response).to have_http_status(:unauthorized)
      expect(response.headers["WWW-Authenticate"]).to eq("Bearer")

      mcp_request("tools/list", token: "tq_unknown")
      expect(response).to have_http_status(:unauthorized)

      mcp_request("tools/list", path: mcp_secret_path(token: "tq_unknown"), headers: {})
      expect(response).to have_http_status(:not_found)
    end

    it "answers POST only" do
      get mcp_path
      expect(response).to have_http_status(:method_not_allowed)
      expect(response.headers["Allow"]).to eq("POST")
    end
  end

  describe "tools" do
    it "add_cards creates cards and reports duplicates" do
      create(:card, user:, es: "el coche; el carro", de: "das Auto")
      result = call_tool("add_cards", cards: [
        { es: "el carro", de: "das Auto" },
        { es: "Yo {{tengo}} dos hermanos.", de: "Ich habe zwei Geschwister.", hint: "tener", tags: [ "Lektion 2", "verb" ] },
        { es: "la casa", de: "das Haus", directions: [ "de_es" ] }
      ])

      expect(result["created"].map { it.slice("kind", "es", "tags") }).to eq([
        { "kind" => "cloze", "es" => "Yo {{tengo}} dos hermanos.", "tags" => %w[lektion-2 verb] },
        { "kind" => "vocab", "es" => "la casa", "tags" => [] }
      ])
      expect(result["skipped_duplicates"]).to eq([ { "es" => "el carro", "existing_id" => user.cards.first.id } ])
      expect(user.cards.find_by!(es: "la casa").review_items.map(&:direction)).to eq(%w[de_es])
    end

    it "add_cards rejects more than 200 cards" do
      body = mcp_request("tools/call", { name: "add_cards", arguments: { cards: Array.new(201) { { es: "x#{it}", de: "y" } } } })
      expect(body["error"] || body.dig("result", "isError")).to be_present
      expect(user.cards).to be_empty
    end

    it "search_cards finds by text, tags and kind" do
      perro = create(:card, user:, es: "el perro", de: "der Hund", tag_names: "tiere")
      create(:card, :cloze, user:, tag_names: "tiere")
      create(:card, user:, es: "la casa", de: "das Haus")

      expect(call_tool("search_cards", q: "hund")).to include("total" => 1, "cards" => [ include("id" => perro.id, "tags" => %w[tiere], "suspended" => false) ])
      expect(call_tool("search_cards", tags: [ "Tiere" ], kind: "cloze")["cards"].map { it["kind"] }).to eq(%w[cloze])
      expect(call_tool("search_cards", limit: 1)).to include("total" => 3, "cards" => [ include("es" => "la casa") ])
    end

    it "list_tags counts cards per tag and returns the stats" do
      create(:card, user:, tag_names: "tiere a1")
      create(:card, :cloze, user:, tag_names: "a1")

      expect(call_tool("list_tags")).to eq(
        "tags" => [ { "tag" => "a1", "count" => 2 }, { "tag" => "tiere", "count" => 1 } ],
        "stats" => { "cards" => 2, "due" => 0, "new" => 3, "reviewed_today" => 0 }
      )
    end

    it "get_weak_cards returns lapsed items with the last three wrong answers" do
      card = create(:card, user:, es: "el coche", de: "das Auto", tag_names: "a1")
      item = card.review_items.find_by!(direction: "de_es")
      item.update!(state: Scheduler::State::REVIEW, reps: 5, lapses: 2, difficulty: 5)
      [ [ "el coche", "correct" ], [ "la coche", "article" ], [ "el auto", "wrong" ], [ nil, "skipped" ], [ "el cocho", "typo" ], [ "coche", "wrong" ] ]
        .each_with_index { |(answer, result), i| item.review_logs.create!(rating: 1, answer:, result:, reviewed_at: (10 - i).days.ago) }
      create(:card, user:, es: "la casa").review_items.first.update!(state: Scheduler::State::REVIEW, reps: 3, difficulty: 4)

      weak = call_tool("get_weak_cards")
      expect(weak.size).to eq(1)
      expect(weak.first).to include("id" => card.id, "dir" => "de_es", "tags" => %w[a1], "recent_wrong_answers" => "coche | el cocho | el auto")
      expect(call_tool("get_weak_cards", tags: [ "andere" ])).to eq([])
    end

    it "add_conjugations creates verb tables and skips the same verb and tense" do
      create(:card, :conjugation, user:)
      result = call_tool("add_conjugations", conjugations: [
        { verb: "tener", tense: "presente", forms: %w[a b c d e f], de: "haben" },
        { verb: "ir", tense: "presente", forms: [ "voy", "vas", "va", "vamos", "-", "van" ], de: "gehen", hint: "unregelmäßig", tags: [ "verb" ] }
      ])
      expect(result["skipped_duplicates"].map { it["es"] }).to eq([ "tener (presente): a, b, c, d, e, f" ])
      expect(result["created"].sole).to include("kind" => "conjugation", "es" => "ir (presente): voy, vas, va, vamos, -, van", "tags" => %w[verb])
      expect(user.cards.find_by!(de: "gehen").review_items.map(&:direction)).to eq(%w[conjugation])
    end

    it "get_recent_mistakes returns recent wrong, almost right and uncovered answers, newest first" do
      item = create(:card, user:, es: "el café", de: "der Kaffee").review_items.find_by!(direction: "de_es")
      [ [ "el cafe", "accent", 1 ], [ "el café", "correct", 2 ], [ "la té", "wrong", 3 ], [ nil, "skipped", 20 ] ]
        .each { |answer, result, days| item.review_logs.create!(rating: 2, answer:, result:, reviewed_at: days.days.ago) }
      other = create(:card, es: "la leche").review_items.first
      other.review_logs.create!(rating: 1, answer: "x", result: "wrong", reviewed_at: 1.hour.ago)

      mistakes = call_tool("get_recent_mistakes")
      expect(mistakes.map { it["answer"] }).to eq([ "el cafe", "la té" ])
      expect(mistakes.first).to include("dir" => "de_es", "result" => "accent", "card" => include("es" => "el café"))
      expect(call_tool("get_recent_mistakes", days: 30, limit: 1).size).to eq(1)
      expect(call_tool("get_recent_mistakes", days: 30).last["result"]).to eq("skipped")
    end

    it "update_card changes only the given fields and returns the items" do
      card = create(:card, user:, es: "el perro", de: "der Hund", hint: "Tier", tag_names: "tiere")
      result = call_tool("update_card", id: card.id, de: "der Hund; der Köter", hint: nil, tags: [ "a1" ], directions: [ "es_de" ], suspended: true)

      expect(result).to include("es" => "el perro", "de" => "der Hund; der Köter", "hint" => nil, "tags" => %w[a1], "suspended" => true)
      expect(result["items"].map { it.slice("dir", "state") }).to eq([ { "dir" => "es_de", "state" => "new" } ])
    end

    it "update_card reports validation errors and unknown ids" do
      card = create(:card, user:)
      result = mcp_request("tools/call", { name: "update_card", arguments: { id: card.id, es: "" } })["result"]
      expect(result).to include("isError" => true, "content" => [ include("text" => "Spanisch muss ausgefüllt werden") ])

      result = mcp_request("tools/call", { name: "update_card", arguments: { id: 0 } })["result"]
      expect(result).to include("isError" => true, "content" => [ include("text" => "Karte 0 nicht gefunden") ])
    end

    it "delete_card deletes the card with its progress" do
      card = create(:card, user:, es: "el perro", de: "der Hund")
      expect(call_tool("delete_card", id: card.id)).to eq("deleted" => { "id" => card.id, "es" => "el perro", "de" => "der Hund" })
      expect(Card.exists?(card.id)).to be(false)
      expect(ReviewItem.where(card_id: card.id)).to be_empty
    end
  end

  describe "lessons" do
    def tool_error(name, **arguments)
      result = mcp_request("tools/call", { name:, arguments: })["result"]
      result["isError"] ? result["content"].first["text"] : raise("expected an error from #{name}")
    end

    it "create_lesson, update_lesson and list_lessons manage lessons with their status" do
      created = call_tool("create_lesson", title: "Kapitel 3", description: "Familie")
      expect(created).to include("title" => "Kapitel 3", "cards" => 0, "status" => { "new" => 0, "learning" => 0, "secure" => 0 })
      expect(tool_error("create_lesson", title: "Kapitel 3")).to include("gibt es schon")

      create(:card, user:, tag_names: "lektion-1")
      from_tag = call_tool("create_lesson", from_tag: "lektion-1")
      expect(from_tag).to include("title" => "lektion-1", "cards" => 1, "status" => include("new" => 1))

      updated = call_tool("update_lesson", id: created["id"], title: "Kapitel 4", description: nil)
      expect(updated).to include("title" => "Kapitel 4", "description" => nil)

      expect(call_tool("list_lessons")["lessons"].map { it["title"] }).to eq([ "Kapitel 4", "lektion-1" ])
    end

    it "add_cards and add_conjugations file cards into a lesson by title or id, duplicates included" do
      known = create(:card, user:, es: "el perro")
      result = call_tool("add_cards", lesson: "Kapitel 5", cards: [ { es: "el perro", de: "der Hund" }, { es: "el gato", de: "die Katze" } ])
      lesson = user.lessons.find_by!(title: "Kapitel 5")
      expect(result).to include("lesson" => { "id" => lesson.id, "title" => "Kapitel 5" }, "assigned_existing" => [ known.id ])
      expect(lesson.cards.map(&:es)).to contain_exactly("el perro", "el gato")

      call_tool("add_conjugations", lesson: lesson.id, conjugations: [ { verb: "ser", tense: "presente", forms: %w[soy eres es somos sois son], de: "sein" } ])
      expect(lesson.cards.reload.size).to eq(3)
      expect(tool_error("add_cards", lesson: 999_999, cards: [ { es: "la casa", de: "das Haus" } ])).to eq("Lektion 999999 nicht gefunden")
      expect(user.cards.find_by(es: "la casa")).to be_nil
    end

    it "add_to_lesson, remove_from_lesson, search_cards and delete_lesson" do
      lesson = create(:lesson, user:, title: "Por y para")
      por, para = create(:card, user:, es: "por"), create(:card, user:, es: "para")

      added = call_tool("add_to_lesson", lesson_id: lesson.id, card_ids: [ por.id, para.id, 999_999 ])
      expect(added).to include("not_found" => [ 999_999 ], "lesson" => include("cards" => 2))
      expect(call_tool("add_to_lesson", lesson_id: lesson.id, card_ids: [ por.id ])["lesson"]["cards"]).to eq(2)

      found = call_tool("search_cards", lesson: "Por y para")
      expect(found["total"]).to eq(2)
      expect(found["cards"].first["lessons"]).to eq([ "Por y para" ])
      expect(tool_error("search_cards", lesson: "Gibt es nicht")).to eq("Lektion Gibt es nicht nicht gefunden")

      expect(call_tool("remove_from_lesson", lesson_id: lesson.id, card_ids: [ para.id ])["removed"]).to eq(1)
      expect(call_tool("search_cards", lesson: lesson.id)["cards"].map { it["es"] }).to eq([ "por" ])

      expect(call_tool("delete_lesson", id: lesson.id)).to eq("deleted" => { "id" => lesson.id, "title" => "Por y para" })
      expect(user.cards.count).to eq(2)
    end
  end

  describe "user isolation" do
    let(:other_card) { create(:card, es: "el gato", de: "die Katze", tag_names: "fremd") }

    before { other_card.review_items.first.review!(1, answer: "el perro", result: "wrong") }

    it "never shows, changes or deletes another user's cards" do
      expect(call_tool("search_cards", q: "gato")["total"]).to eq(0)
      expect(call_tool("list_tags")["tags"]).to eq([])
      expect(call_tool("get_weak_cards")).to eq([])

      update = mcp_request("tools/call", { name: "update_card", arguments: { id: other_card.id, es: "hackeado" } })["result"]
      delete = mcp_request("tools/call", { name: "delete_card", arguments: { id: other_card.id } })["result"]
      expect([ update, delete ]).to all(include("isError" => true))
      expect(other_card.reload.es).to eq("el gato")
    end

    it "never shows, changes or fills another user's lessons" do
      foreign = create(:lesson, user: other_card.user, title: "Fremd")
      foreign.add_cards([ other_card ])
      mine = create(:card, user:)

      expect(call_tool("list_lessons")["lessons"]).to eq([])
      results = [
        mcp_request("tools/call", { name: "update_lesson", arguments: { id: foreign.id, title: "Meins" } }),
        mcp_request("tools/call", { name: "delete_lesson", arguments: { id: foreign.id } }),
        mcp_request("tools/call", { name: "add_to_lesson", arguments: { lesson_id: foreign.id, card_ids: [ mine.id ] } }),
        mcp_request("tools/call", { name: "remove_from_lesson", arguments: { lesson_id: foreign.id, card_ids: [ other_card.id ] } }),
        mcp_request("tools/call", { name: "add_cards", arguments: { lesson: foreign.id, cards: [ { es: "la casa", de: "das Haus" } ] } }),
        mcp_request("tools/call", { name: "search_cards", arguments: { lesson: foreign.id } })
      ].map { it["result"] }
      expect(results).to all(include("isError" => true))
      expect(foreign.reload.cards).to eq([ other_card ])
      expect(foreign.title).to eq("Fremd")

      own = call_tool("add_cards", lesson: "Fremd", cards: [ { es: "la casa", de: "das Haus" } ])
      expect(own["lesson"]["id"]).not_to eq(foreign.id)
      from_tag = mcp_request("tools/call", { name: "create_lesson", arguments: { from_tag: "fremd" } })["result"]
      expect(from_tag["content"].first["text"]).to eq("Unbekannter Tag.")
    end

    it "checks duplicates and creates cards within the token owner's cards only" do
      result = call_tool("add_cards", cards: [ { es: "el gato", de: "die Katze" } ])
      expect(result["skipped_duplicates"]).to eq([])
      expect(user.cards.pluck(:es)).to eq([ "el gato" ])
      expect(other_card.user.cards.count).to eq(1)
    end
  end
end
