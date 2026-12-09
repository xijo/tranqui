class CreateCards < ActiveRecord::Migration[8.1]
  def change
    create_table :cards do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :kind, null: false
      t.text :es, null: false
      t.text :de, null: false
      t.string :hint
      t.text :notes
      t.boolean :suspended, null: false, default: false

      t.timestamps
    end
  end
end
