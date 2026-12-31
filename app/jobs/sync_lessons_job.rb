class SyncLessonsJob < ApplicationJob
  def perform
    Lesson.following.find_each { SyncLesson.call(lesson: it) }
  end
end
