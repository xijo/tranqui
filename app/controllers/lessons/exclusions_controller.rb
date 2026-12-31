# Takes the cards a subscriber removed from a subscribed lesson back in.
class Lessons::ExclusionsController < ApplicationController
  def destroy
    lesson = Current.user.lessons.find(params[:lesson_id])
    lesson.exclusions.delete_all
    SyncLesson.call(lesson:)
    redirect_to lesson, notice: "Die herausgenommenen Karten sind wieder in der Lektion."
  end
end
