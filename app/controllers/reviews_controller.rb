class ReviewsController < ApplicationController
  def create
    study_session = Current.user.study_sessions.find(params[:study_session_id])
    RecordReview.call(study_session:, **params.permit(:review_item_id, :rating, :answer, :result).to_h.symbolize_keys)
    redirect_to study_session, status: :see_other
  end
end
