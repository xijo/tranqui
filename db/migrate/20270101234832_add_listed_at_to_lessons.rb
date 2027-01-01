class AddListedAtToLessons < ActiveRecord::Migration[8.1]
  def change
    add_column :lessons, :listed_at, :datetime
  end
end
