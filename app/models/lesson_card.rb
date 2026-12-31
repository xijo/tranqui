class LessonCard < ApplicationRecord
  belongs_to :lesson
  belongs_to :card

  # Deletes the memberships and remembers those the sync made, so it doesn't bring them back. Returns the number deleted.
  def self.remove!
    transaction do
      rows = where.not(source_card_id: nil).pluck(:lesson_id, :source_card_id).map { |lesson_id, source_card_id| { lesson_id:, source_card_id: } }
      LessonExclusion.insert_all(rows, unique_by: %i[lesson_id source_card_id]) if rows.any?
      delete_all
    end
  end
end
