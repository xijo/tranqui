class StudySessionsController < ApplicationController
  def create
    result = StartStudySession.call(user: Current.user, filter: filter, remember: params.key?(:filter))

    if result.success?
      redirect_to result.study_session
    else
      redirect_to root_path, alert: result.error
    end
  end

  def show
    @study_session = Current.user.study_sessions.find(params[:id])
  end

  private
    # The free-practice form sends filter[…], the home buttons only mode and limit.
    def filter
      attributes = params.key?(:filter) ? params.expect(filter: [ :mode, :limit, directions: [], tags: [] ]) : params.permit(:mode, :limit)
      PracticeFilter.parse(attributes.to_h.compact_blank)
    end
end
