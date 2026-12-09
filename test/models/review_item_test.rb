require "test_helper"

class ReviewItemTest < ActiveSupport::TestCase
  test "review! applies the scheduler and writes a log" do
    item = review_items(:coche_de_es)
    now = Time.zone.parse("2026-01-05 10:00")
    expected = item.preview(now)[3]

    assert_difference -> { item.review_logs.count } do
      item.review!(3, answer: "el coche", result: "correct", now: now)
    end
    item.reload
    assert_equal expected, item.due
    assert_equal Scheduler::State::LEARNING, item.state
    assert_equal 1, item.reps
    assert_equal now, item.last_review_at
    log = item.review_logs.last
    assert_equal [ 3, "el coche", "correct", now ], [ log.rating, log.answer, log.result, log.reviewed_at ]
  end

  test "scopes" do
    item = review_items(:coche_de_es)
    assert_includes ReviewItem.unseen, item
    item.review!(1)
    assert_includes ReviewItem.seen, item
    assert_not_includes ReviewItem.due_by(Time.current), item
    assert_includes ReviewItem.due_by(2.minutes.from_now), item

    cards(:coche).update!(suspended: true)
    assert_not_includes ReviewItem.active, item
  end

  test "rejects invalid results" do
    assert_raises(ActiveRecord::RecordInvalid) { review_items(:coche_de_es).review!(3, result: "great") }
  end
end
