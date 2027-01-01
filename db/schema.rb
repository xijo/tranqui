# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2027_01_01_234832) do
  create_table "api_tokens", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "name", null: false
    t.string "token_digest", null: false
    t.datetime "last_used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["token_digest"], name: "index_api_tokens_on_token_digest", unique: true
    t.index ["user_id"], name: "index_api_tokens_on_user_id"
  end

  create_table "card_tags", force: :cascade do |t|
    t.integer "card_id", null: false
    t.integer "tag_id", null: false
    t.index ["card_id", "tag_id"], name: "index_card_tags_on_card_id_and_tag_id", unique: true
    t.index ["tag_id"], name: "index_card_tags_on_tag_id"
  end

  create_table "cards", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "kind", null: false
    t.text "es", null: false
    t.text "de", null: false
    t.string "hint"
    t.text "notes"
    t.boolean "suspended", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "source_card_id"
    t.datetime "edited_locally_at"
    t.index ["source_card_id"], name: "index_cards_on_source_card_id"
    t.index ["user_id"], name: "index_cards_on_user_id"
  end

  create_table "invitations", force: :cascade do |t|
    t.string "token", null: false
    t.datetime "expires_at", null: false
    t.datetime "used_at"
    t.integer "created_by_id"
    t.integer "used_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "note"
    t.index ["created_by_id"], name: "index_invitations_on_created_by_id"
    t.index ["token"], name: "index_invitations_on_token", unique: true
    t.index ["used_by_id"], name: "index_invitations_on_used_by_id"
  end

  create_table "lesson_cards", force: :cascade do |t|
    t.integer "lesson_id", null: false
    t.integer "card_id", null: false
    t.datetime "created_at", null: false
    t.integer "source_card_id"
    t.index ["card_id"], name: "index_lesson_cards_on_card_id"
    t.index ["lesson_id", "card_id"], name: "index_lesson_cards_on_lesson_id_and_card_id", unique: true
  end

  create_table "lesson_exclusions", force: :cascade do |t|
    t.integer "lesson_id", null: false
    t.integer "source_card_id", null: false
    t.datetime "created_at", null: false
    t.index ["lesson_id", "source_card_id"], name: "index_lesson_exclusions_on_lesson_id_and_source_card_id", unique: true
  end

  create_table "lessons", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "title", null: false
    t.text "description"
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "share_token"
    t.datetime "shared_at"
    t.integer "source_lesson_id"
    t.datetime "synced_at"
    t.datetime "listed_at"
    t.index ["share_token"], name: "index_lessons_on_share_token", unique: true
    t.index ["source_lesson_id"], name: "index_lessons_on_source_lesson_id"
    t.index ["user_id", "source_lesson_id"], name: "index_lessons_on_user_id_and_source_lesson_id", unique: true
    t.index ["user_id", "title"], name: "index_lessons_on_user_id_and_title", unique: true
    t.index ["user_id"], name: "index_lessons_on_user_id"
  end

  create_table "push_subscriptions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "endpoint", null: false
    t.string "p256dh", null: false
    t.string "auth", null: false
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["endpoint"], name: "index_push_subscriptions_on_endpoint", unique: true
    t.index ["user_id"], name: "index_push_subscriptions_on_user_id"
  end

  create_table "review_items", force: :cascade do |t|
    t.integer "card_id", null: false
    t.string "direction", null: false
    t.datetime "due", null: false
    t.float "stability", default: 0.0, null: false
    t.float "difficulty", default: 0.0, null: false
    t.integer "elapsed_days", default: 0, null: false
    t.integer "scheduled_days", default: 0, null: false
    t.integer "learning_steps", default: 0, null: false
    t.integer "reps", default: 0, null: false
    t.integer "lapses", default: 0, null: false
    t.integer "state", default: 0, null: false
    t.datetime "last_review_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["card_id", "direction"], name: "index_review_items_on_card_id_and_direction", unique: true
    t.index ["due"], name: "index_review_items_on_due"
  end

  create_table "review_logs", force: :cascade do |t|
    t.integer "review_item_id", null: false
    t.integer "rating", null: false
    t.string "answer"
    t.string "result"
    t.datetime "reviewed_at", null: false
    t.integer "study_session_id"
    t.integer "state_after"
    t.float "stability_after"
    t.index ["review_item_id"], name: "index_review_logs_on_review_item_id"
    t.index ["reviewed_at"], name: "index_review_logs_on_reviewed_at"
    t.index ["study_session_id"], name: "index_review_logs_on_study_session_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "study_sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "mode", null: false
    t.json "filter", default: {}, null: false
    t.json "queue", default: [], null: false
    t.integer "position", default: 0, null: false
    t.json "requeue_counts", default: {}, null: false
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_study_sessions_on_user_id"
  end

  create_table "tags", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "name"], name: "index_tags_on_user_id_and_name", unique: true
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "admin", default: false, null: false
    t.json "practice_preferences", default: {}, null: false
    t.boolean "speak_answers", default: false, null: false
    t.string "reminder_rhythm", default: "off", null: false
    t.json "reminder_weekdays", default: [], null: false
    t.string "reminder_time", default: "18:00", null: false
    t.string "time_zone", default: "Europe/Berlin", null: false
    t.datetime "last_reminded_at"
    t.datetime "blocked_at"
    t.datetime "approved_at"
    t.string "color_scheme", default: "system", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "api_tokens", "users", on_delete: :cascade
  add_foreign_key "card_tags", "cards", on_delete: :cascade
  add_foreign_key "card_tags", "tags", on_delete: :cascade
  add_foreign_key "cards", "cards", column: "source_card_id", on_delete: :nullify
  add_foreign_key "cards", "users", on_delete: :cascade
  add_foreign_key "invitations", "users", column: "created_by_id"
  add_foreign_key "invitations", "users", column: "used_by_id"
  add_foreign_key "lesson_cards", "cards", on_delete: :cascade
  add_foreign_key "lesson_cards", "lessons", on_delete: :cascade
  add_foreign_key "lesson_exclusions", "lessons", on_delete: :cascade
  add_foreign_key "lessons", "lessons", column: "source_lesson_id", on_delete: :nullify
  add_foreign_key "lessons", "users", on_delete: :cascade
  add_foreign_key "push_subscriptions", "users"
  add_foreign_key "review_items", "cards", on_delete: :cascade
  add_foreign_key "review_logs", "review_items", on_delete: :cascade
  add_foreign_key "review_logs", "study_sessions", on_delete: :nullify
  add_foreign_key "sessions", "users"
  add_foreign_key "study_sessions", "users", on_delete: :cascade
  add_foreign_key "tags", "users", on_delete: :cascade
end
