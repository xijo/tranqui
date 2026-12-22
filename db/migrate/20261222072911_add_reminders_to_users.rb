class AddRemindersToUsers < ActiveRecord::Migration[8.1]
  def change
    change_table :users, bulk: true do |t|
      t.string :reminder_rhythm, default: "off", null: false
      t.json :reminder_weekdays, default: [], null: false
      t.string :reminder_time, default: "18:00", null: false
      t.string :time_zone, default: "Europe/Berlin", null: false
      t.datetime :last_reminded_at
    end
  end
end
