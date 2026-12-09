class CreateReviewLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :review_logs do |t|
      t.references :review_item, null: false, foreign_key: { on_delete: :cascade }
      t.integer :rating, null: false
      t.string :answer
      t.string :result
      t.datetime :reviewed_at, null: false
    end
    add_index :review_logs, :reviewed_at
  end
end
