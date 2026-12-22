require "rails_helper"

RSpec.describe Reminder do
  let(:user) { create(:user, reminder_rhythm: "daily", reminder_time: "18:00", time_zone: "Europe/Berlin") }
  # Wednesday, 18:10 in Berlin.
  let(:now) { Time.find_zone("Europe/Berlin").local(2026, 12, 23, 18, 10) }

  def due?(at = now) = described_class.new(user.reload, now: at).due?

  def practice(at)
    item = create(:card, user:).review_items.first
    ReviewLog.create!(review_item: item, rating: 3, reviewed_at: at)
  end

  it "reminds daily from the chosen time for two hours" do
    expect(due?(now.change(hour: 17, min: 59))).to be(false)
    expect(due?).to be(true)
    expect(due?(now.change(hour: 20, min: 1))).to be(false)
  end

  it "uses the user's time zone" do
    user.update!(time_zone: "America/New_York")
    expect(due?).to be(false)
    expect(due?(Time.find_zone("America/New_York").local(2026, 12, 23, 18, 5))).to be(true)
  end

  it "stays quiet when switched off, already sent or already practiced today" do
    user.update!(reminder_rhythm: "off")
    expect(due?).to be(false)

    user.update!(reminder_rhythm: "daily", last_reminded_at: now.change(hour: 18, min: 0))
    expect(due?).to be(false)

    user.update!(last_reminded_at: 1.day.before(now))
    practice(now.change(hour: 9))
    expect(due?).to be(false)
  end

  it "skips a day after a reminder or practice every other day" do
    user.update!(reminder_rhythm: "every_other_day", last_reminded_at: 1.day.before(now))
    expect(due?).to be(false)

    user.update!(last_reminded_at: 2.days.before(now))
    expect(due?).to be(true)

    practice(1.day.before(now))
    expect(due?).to be(false)
  end

  it "reminds on the chosen weekdays only" do
    user.update!(reminder_rhythm: "weekdays", reminder_weekdays: [ 1, 3 ])
    expect(due?).to be(true)
    expect(due?(1.day.after(now))).to be(false)
  end

  it "finds the users due with at least one device" do
    create(:push_subscription, user:)
    create(:user, reminder_rhythm: "daily")
    create(:push_subscription, user: create(:user, reminder_rhythm: "off"))
    expect(described_class.due_users(now:)).to eq([ user ])
  end
end
