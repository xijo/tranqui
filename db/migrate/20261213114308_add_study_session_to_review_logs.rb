class AddStudySessionToReviewLogs < ActiveRecord::Migration[8.1]
  def change
    add_reference :review_logs, :study_session, foreign_key: { on_delete: :nullify }
  end
end
