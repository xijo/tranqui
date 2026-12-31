# The preview of a shared lesson at /l/:share_token, also for signed-out visitors, and subscribing to it.
class SharedLessonsController < ApplicationController
  PREVIEW_CARDS = 10

  allow_unauthenticated_access only: :show
  before_action :set_lesson

  def show
    if authenticated? && Current.user.approved?
      @own = @lesson.user_id == Current.user.id
      @subscription = Current.user.lessons.find_by(source_lesson: @lesson)
    elsif !authenticated?
      session[:return_to_after_authenticating] = request.url
    end
    @cards = @lesson.cards.order("lesson_cards.id").limit(PREVIEW_CARDS)
    @count = @lesson.lesson_cards.count
  end

  def subscribe
    result = SubscribeToLesson.call(user: Current.user, share_token: params[:share_token])
    if result.success?
      redirect_to result.lesson, notice: "Abonniert. Die Karten sind jetzt bei dir."
    else
      redirect_to shared_lesson_path(params[:share_token]), alert: result.error
    end
  end

  private
    # The one place that reads another user's lesson (see DECISIONS.md): only a shared one, only by its token.
    def set_lesson
      @lesson = Lesson.shared.find_by!(share_token: params[:share_token].to_s)
    end
end
