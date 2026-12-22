class AddApprovedAtToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :approved_at, :datetime
    up_only { execute "UPDATE users SET approved_at = created_at" }
  end
end
