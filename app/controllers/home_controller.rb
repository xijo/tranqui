class HomeController < ApplicationController
  def show
    @stats = PracticeStats.new(Current.user)
    @filter = Current.user.practice_filter
    @lessons = Current.user.lessons.ordered
    @filter.lesson_id = params[:lesson_id] if params[:lesson_id].present?
    @filter.lesson_id = nil unless @lessons.any? { it.id == @filter.lesson_id }
    @continue = @lessons.to_continue
    @tags = Current.user.tags.joins(:card_tags).group(:id).order(:name).select("tags.*, COUNT(*) AS cards_count")
  end
end
