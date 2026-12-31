class AddStateAfterToReviewLogs < ActiveRecord::Migration[8.1]
  def change
    add_column :review_logs, :state_after, :integer
    add_column :review_logs, :stability_after, :float
  end
end
