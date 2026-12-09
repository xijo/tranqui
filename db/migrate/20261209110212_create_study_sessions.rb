class CreateStudySessions < ActiveRecord::Migration[8.1]
  def change
    create_table :study_sessions do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :mode, null: false
      t.json :filter, null: false, default: {}
      t.json :queue, null: false, default: []
      t.integer :position, null: false, default: 0
      t.json :requeue_counts, null: false, default: {}
      t.datetime :finished_at

      t.timestamps
    end
  end
end
