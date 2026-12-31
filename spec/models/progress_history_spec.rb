require "rails_helper"

RSpec.describe ProgressHistory do
  let(:user) { create(:user, time_zone: "Europe/Berlin") }
  let(:zone) { ActiveSupport::TimeZone["Europe/Berlin"] }
  let(:now) { zone.parse("2026-12-30 12:00") }
  let(:review) { Scheduler::State::REVIEW }

  def item(es = "palabra")
    create(:card, user:, es:, directions: %w[de_es]).review_items.first
  end

  def log(item, at, state = nil, stability = nil)
    ReviewLog.create!(review_item: item, rating: 3, reviewed_at: zone.parse(at), state_after: state, stability_after: stability)
  end

  def history = described_class.new(user, now:)

  it "covers twelve weeks from Monday to Monday in the user's time zone" do
    weeks = history.weeks
    expect([ weeks.size, weeks.first.starts_on, weeks.last.starts_on ]).to eq([ 12, Date.new(2026, 10, 12), Date.new(2026, 12, 28) ])
    expect(history).not_to be_any
  end

  it "counts reviews per week and leaves out older ones and other users" do
    sol = item("el sol")
    log(sol, "2026-12-28 00:30")
    log(sol, "2026-12-27 23:30")
    log(sol, "2026-10-11 10:00")
    log(create(:card, es: "la luna").review_items.first, "2026-12-29 10:00")

    weeks = history.weeks
    expect(weeks.last.reviews).to eq(1)
    expect(weeks[-2].reviews).to eq(1)
    expect(weeks.sum(&:reviews)).to eq(2)
    expect(history.max(:reviews)).to eq(1)
  end

  it "counts a direction once when it becomes secure, not on every review while it stays secure" do
    growing = item("el sol")
    log(growing, "2026-12-14 10:00", Scheduler::State::LEARNING, 2.0)
    log(growing, "2026-12-21 10:00", review, LearningStatus::SECURE_DAYS + 1.0)
    log(growing, "2026-12-29 10:00", review, 40.0)

    unknown = item("la luna")
    log(unknown, "2026-12-01 10:00")
    log(unknown, "2026-12-29 10:00", review, 30.0)

    relapsed = item("el mar")
    log(relapsed, "2026-11-02 10:00", review, 25.0)
    log(relapsed, "2026-11-09 10:00", Scheduler::State::RELEARNING, 5.0)
    log(relapsed, "2026-11-16 10:00", review, 22.0)

    secured = history.weeks.to_h { [ it.starts_on.to_s, it.secured ] }.select { _2.positive? }
    expect(secured).to eq("2026-11-02" => 1, "2026-11-16" => 1, "2026-12-21" => 1)
  end

  it "says since when secured directions are recorded, while that is inside the shown weeks" do
    expect(history.secured_recorded_since).to eq(Date.new(2026, 12, 30))

    log(item, "2026-12-29 10:00", review, 3.0)
    expect(history.secured_recorded_since).to eq(Date.new(2026, 12, 29))

    log(item("el mar"), "2026-10-01 10:00", review, 3.0)
    expect(history.secured_recorded_since).to be_nil
  end
end
