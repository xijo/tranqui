class Lessons::SharesController < ApplicationController
  before_action :set_lesson

  def create
    @lesson.share!
    redirect_to lesson_path(@lesson, anchor: "teilen")
  end

  def destroy
    @lesson.unshare!
    redirect_to lesson_path(@lesson, anchor: "teilen"), notice: "Die Lektion wird nicht mehr geteilt. Abos behalten ihre Karten."
  end

  private
    def set_lesson
      @lesson = Current.user.lessons.find(params[:lesson_id])
    end
end
