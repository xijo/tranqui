class AddSpeakAnswersToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :speak_answers, :boolean, default: false, null: false
  end
end
