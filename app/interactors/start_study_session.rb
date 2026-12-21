# Builds the queue for a new study session.
#
# In:  user, filter (PracticeFilter), remember (store the filter as the user's free-practice choice)
# Out: study_session; fails with error when the filter is invalid or no card matches
class StartStudySession
  include Interactor

  def call
    filter = context.filter
    context.fail!(error: filter.errors.full_messages.to_sentence) if filter.invalid?
    context.user.update!(practice_preferences: filter.to_h) if context.remember

    item_ids = StudySession::Queue.build(context.user, filter)
    context.fail!(error: "Keine passenden Karten.") if item_ids.empty?

    context.study_session = context.user.study_sessions.create!(mode: filter.mode, filter: filter.to_h.except("mode"), queue: item_ids)
  end
end
