class StudySessionsController < ApplicationController
  def create
    result = StartStudySession.call(user: Current.user, filter: filter, remember: params.key?(:filter))

    if result.success?
      redirect_to result.study_session
    else
      redirect_back_or_to root_path, alert: result.error
    end
  end

  def show
    @study_session = Current.user.study_sessions.find(params[:id])
  end

  private
    # The free-practice form sends filter[…], the home and lesson buttons only mode, limit and lesson_id.
    def filter
      attributes = params.key?(:filter) ? params.expect(filter: [ :mode, :limit, :lesson_id, directions: [], tags: [] ]) : params.permit(:mode, :limit, :lesson_id)
      PracticeFilter.parse(attributes.to_h.compact_blank)
    end
end
