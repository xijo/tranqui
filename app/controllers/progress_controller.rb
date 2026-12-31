class ProgressController < ApplicationController
  def show
    @status = LearningStatus.new(Current.user.review_items.active)
    @last_reviewed_at = Current.user.lessons.last_reviewed_at
    # Last practiced first, then the never practiced ones in their usual order.
    @lessons = Current.user.lessons.ordered.each_with_index.sort_by { |lesson, index| [ -@last_reviewed_at[lesson.id].to_f, index ] }.map(&:first)
    @history = ProgressHistory.new(Current.user)
  end
end
