# A source card the subscriber took out of a subscribed lesson. SyncLesson doesn't add it again.
class LessonExclusion < ApplicationRecord
  belongs_to :lesson
end
