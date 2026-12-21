class HomeController < ApplicationController
  def show
    @stats = PracticeStats.new(Current.user)
    @filter = Current.user.practice_filter
    @tags = Current.user.tags.joins(:card_tags).group(:id).order(:name).select("tags.*, COUNT(*) AS cards_count")
  end
end
