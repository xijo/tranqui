class CreateLessonExclusions < ActiveRecord::Migration[8.1]
  def change
    # Source cards a subscriber took out of a subscribed lesson, so the sync doesn't bring them back.
    create_table :lesson_exclusions do |t|
      t.references :lesson, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.integer :source_card_id, null: false
      t.datetime :created_at, null: false
    end
    add_index :lesson_exclusions, %i[lesson_id source_card_id], unique: true
  end
end
