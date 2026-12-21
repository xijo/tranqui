class AddPracticePreferencesToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :practice_preferences, :json, default: {}, null: false
  end
end
