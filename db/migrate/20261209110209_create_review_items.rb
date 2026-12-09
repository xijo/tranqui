class CreateReviewItems < ActiveRecord::Migration[8.1]
  def change
    create_table :review_items do |t|
      t.references :card, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.string :direction, null: false
      t.datetime :due, null: false
      t.float :stability, null: false, default: 0
      t.float :difficulty, null: false, default: 0
      t.integer :elapsed_days, null: false, default: 0
      t.integer :scheduled_days, null: false, default: 0
      t.integer :learning_steps, null: false, default: 0
      t.integer :reps, null: false, default: 0
      t.integer :lapses, null: false, default: 0
      t.integer :state, null: false, default: 0
      t.datetime :last_review_at

      t.timestamps
    end
    add_index :review_items, %i[card_id direction], unique: true
    add_index :review_items, :due
  end
end
