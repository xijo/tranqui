class CreateLessons < ActiveRecord::Migration[8.1]
  def change
    create_table :lessons do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :title, null: false
      t.text :description
      t.integer :position, null: false, default: 0
      t.timestamps
      t.index %i[user_id title], unique: true
    end

    create_table :lesson_cards do |t|
      t.references :lesson, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :card, null: false, foreign_key: { on_delete: :cascade }
      t.datetime :created_at, null: false
      t.index %i[lesson_id card_id], unique: true
    end
  end
end
