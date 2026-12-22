# Whether a user is due for a practice reminder, in the user's time zone. The job checks every 15 minutes and sends
# within WINDOW after the chosen time, so a server that was down at that time does not remind late in the evening.
class Reminder
  RHYTHMS = %w[off daily every_other_day weekdays].freeze
  WINDOW = 2.hours
  TITLE = "Tranqui"
  BODY = "Lust auf ein paar Karten?"

  def self.due_users(now: Time.current)
    User.where.not(reminder_rhythm: "off").where(id: PushSubscription.select(:user_id)).select { new(it, now:).due? }
  end

  def initialize(user, now: Time.current)
    @user = user
    @now = now.in_time_zone(user.time_zone)
  end

  def due?
    return false if @user.reminder_rhythm == "off" || !in_window?
    return false if reminded_on?(today) || practiced_on?(today)

    case @user.reminder_rhythm
    when "daily" then true
    when "every_other_day" then !reminded_on?(today - 1) && !practiced_on?(today - 1)
    when "weekdays" then @user.reminder_weekdays.include?(today.wday)
    end
  end

  private
    def today
      @now.to_date
    end

    def in_window?
      hour, minute = @user.reminder_time.split(":").map(&:to_i)
      slot = @now.change(hour:, min: minute)
      @now >= slot && @now < slot + WINDOW
    end

    def reminded_on?(date)
      @user.last_reminded_at&.in_time_zone(@user.time_zone)&.to_date == date
    end

    def practiced_on?(date)
      day = date.in_time_zone(@user.time_zone).all_day
      ReviewLog.where(review_item: @user.review_items, reviewed_at: day).exists?
    end
end
