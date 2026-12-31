class LessonCard < ApplicationRecord
  belongs_to :lesson
  belongs_to :card
end
