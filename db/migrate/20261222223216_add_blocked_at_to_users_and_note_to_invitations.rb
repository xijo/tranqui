class AddBlockedAtToUsersAndNoteToInvitations < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :blocked_at, :datetime
    add_column :invitations, :note, :string
    change_column_null :invitations, :created_by_id, true
  end
end
