# Rates the current item of a study session and moves on.
#
# In:  study_session, review_item_id, rating (1–4), answer, result
# Out: review_item; fails when the item is no longer current (double submit, other tab) or the rating is invalid
class RecordReview
  include Interactor

  def call
    session = context.study_session
    item = session.current_item
    context.fail!(error: :stale) unless item && item.id == context.review_item_id.to_i
    rating = Integer(context.rating, exception: false)
    context.fail!(error: :invalid_rating) unless Scheduler::RATINGS.cover?(rating)

    StudySession.transaction do
      item.review!(rating, answer: context.answer.presence, result: context.result.presence_in(ReviewLog::RESULTS), study_session: session)
      session.advance!(requeue: rating == 1)
    end
    context.review_item = item
  end
end
