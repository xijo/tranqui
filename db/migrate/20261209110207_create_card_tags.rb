class CreateCardTags < ActiveRecord::Migration[8.1]
  def change
    create_table :card_tags do |t|
      t.references :card, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :tag, null: false, foreign_key: { on_delete: :cascade }
    end
    add_index :card_tags, %i[card_id tag_id], unique: true
  end
end
