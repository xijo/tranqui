class AddSharingToLessons < ActiveRecord::Migration[8.1]
  # Adding a foreign key makes Rails rebuild the table in SQLite. Inside a transaction it can't switch foreign keys off,
  # so dropping the old cards table cascaded into review_items, card_tags and lesson_cards (see DECISIONS.md #17).
  disable_ddl_transaction!

  def change
    change_table :lessons do |t|
      t.string :share_token, index: { unique: true }
      t.datetime :shared_at
      t.references :source_lesson, foreign_key: { to_table: :lessons, on_delete: :nullify }
      t.datetime :synced_at
    end
    add_index :lessons, %i[user_id source_lesson_id], unique: true

    change_table :cards do |t|
      t.references :source_card, foreign_key: { to_table: :cards, on_delete: :nullify }
      t.datetime :edited_locally_at
    end

    # Which source card a membership mirrors; nil for cards the subscriber added. No foreign key on purpose: a deleted
    # source card leaves its id behind, and the next sync removes the membership.
    add_column :lesson_cards, :source_card_id, :integer
  end
end
