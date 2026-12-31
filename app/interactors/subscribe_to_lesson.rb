# Subscribes to a shared lesson: a local lesson that follows the source, filled by SyncLesson.
#
# In:  user, share_token
# Out: lesson (the existing one when already subscribed); fails with error
class SubscribeToLesson
  include Interactor

  def call
    user = context.user
    source = Lesson.shared.find_by(share_token: context.share_token.to_s)
    context.fail!(error: "Diese Lektion wird nicht mehr geteilt.") unless source
    context.fail!(error: "Das ist deine eigene Lektion.") if source.user_id == user.id

    context.lesson = user.lessons.find_by(source_lesson: source) || subscribe(user, source)
  end

  private
    def subscribe(user, source)
      Lesson.transaction do
        lesson = user.lessons.create!(title: free_title(user, source.title), description: source.description,
                                      source_lesson: source, synced_at: Time.current)
        SyncLesson.call!(lesson:)
        lesson
      end
    end

    # "Kapitel 3", or "Kapitel 3 (2)" when the subscriber has a lesson with that title already.
    def free_title(user, title)
      taken = user.lessons.pluck(:title)
      (1..).lazy.map { it == 1 ? title : "#{title} (#{it})" }.find { !taken.include?(it) }
    end
end
