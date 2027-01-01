# Puts a shared lesson into the list of shared lessons, or takes it out. The link keeps working either way.
class Lessons::ListingsController < ApplicationController
  before_action :set_lesson

  def create
    @lesson.list!
    redirect_to lesson_path(@lesson, anchor: "teilen")
  end

  def destroy
    @lesson.unlist!
    redirect_to lesson_path(@lesson, anchor: "teilen"), notice: "Nicht mehr in der Liste. Der Link funktioniert weiter."
  end

  private
    def set_lesson
      @lesson = Current.user.lessons.find(params[:lesson_id])
    end
end
