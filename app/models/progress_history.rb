# Reviews and newly secure directions per week, for the progress page. Weeks start on Monday in the user's time zone.
# "Secured" counts the reviews after which a direction became secure (see LearningStatus) while it wasn't before.
# Logs from before state_after was recorded carry no state, so the history of secured directions starts with them.
class ProgressHistory
  WEEKS = 12
  WINDOW_SQL = "OVER (PARTITION BY review_logs.review_item_id ORDER BY review_logs.reviewed_at, review_logs.id)".freeze
  STEPS_SQL = [
    "#{LearningStatus::SECURE_AFTER_SQL} AS secure",
    "LAG(#{LearningStatus::SECURE_AFTER_SQL}) #{WINDOW_SQL} AS was_secure",
    "LAG(review_logs.id) #{WINDOW_SQL} AS previous_id"
  ].map { Arel.sql(it) }.freeze
  Week = Data.define(:starts_on, :reviews, :secured)

  def initialize(user, weeks: WEEKS, now: Time.current)
    @user = user
    @count = weeks
    @now = now.in_time_zone(user.time_zone)
  end

  def weeks
    @weeks ||= begin
      first = @now.beginning_of_week - (@count - 1).weeks
      reviews = tally_weeks(logs.where(reviewed_at: first..).pluck(:reviewed_at))
      secured = tally_weeks(secured_at(first))
      Array.new(@count) do |index|
        starts_on = (first + index.weeks).to_date
        Week.new(starts_on:, reviews: reviews[starts_on].to_i, secured: secured[starts_on].to_i)
      end
    end
  end

  def any?
    weeks.any? { it.reviews.positive? }
  end

  # The day the first review with a recorded state happened (today if none did), or nil when that is before the shown weeks.
  def secured_recorded_since
    since = (logs.where.not(state_after: nil).minimum(:reviewed_at) || @now).in_time_zone(@user.time_zone).to_date
    since unless since <= weeks.first.starts_on
  end

  def max(attribute)
    weeks.map(&attribute).max
  end

  private
    def logs
      ReviewLog.where(review_item_id: @user.review_items.select(:id))
    end

    # A review counts when it left the direction secure and the review before it didn't (or there was none).
    # A previous log without a recorded state is unknown, so it doesn't count.
    def secured_at(from)
      ReviewLog.from(logs.select(:reviewed_at, *STEPS_SQL), :review_logs)
        .where("review_logs.secure = 1 AND (review_logs.previous_id IS NULL OR review_logs.was_secure = 0)")
        .where(reviewed_at: from..).pluck(:reviewed_at)
    end

    def tally_weeks(times)
      times.map { it.in_time_zone(@user.time_zone).beginning_of_week.to_date }.tally
    end
end
