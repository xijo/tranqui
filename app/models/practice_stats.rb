# The three numbers on the home page.
class PracticeStats
  def initialize(user, now: Time.current)
    @user = user
    @now = now
  end

  def due
    @due ||= items.due_by(@now).count
  end

  def new
    @new ||= items.unseen.count
  end

  def reviewed_today
    @reviewed_today ||= ReviewLog.where(review_item: @user.review_items, reviewed_at: @now.beginning_of_day..).count
  end

  def cards?
    @user.cards.exists?
  end

  private
    def items
      @user.review_items.active
    end
end
