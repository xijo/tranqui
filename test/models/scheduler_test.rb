require "test_helper"

class SchedulerTest < ActiveSupport::TestCase
  GOLDEN = JSON.parse(Rails.root.join("test/fixtures/files/fsrs/golden.json").read)

  # ts-fsrs adds intervals as fixed 24h blocks; we add calendar days in Time.zone. UTC makes both agree.
  GOLDEN["sequences"].each do |name, steps|
    test "matches ts-fsrs golden values without fuzz: #{name}" do
      Time.use_zone("UTC") { replay(name, steps) }
    end
  end

  test "intervals are calendar days in the local time zone across DST" do
    now = Time.zone.parse("2026-03-20 10:00")
    due = Scheduler.next(review_state(now, stability: 20.0), 3, now, fuzz: false).due
    assert_operator due.to_date, :>, Date.new(2026, 3, 29)
    assert_equal [ 10, 0 ], [ due.hour, due.min ]
  end

  test "fuzzed intervals stay within the ts-fsrs fuzz range and keep button order" do
    now = Time.zone.parse("2026-01-05 10:00")
    state = review_state(now, stability: 40.0)
    exact = Scheduler.preview(state, now, fuzz: false)

    50.times do |i|
      at = now + i.minutes
      fuzzed = Scheduler.preview(state, at)
      [ 2, 3, 4 ].each do |rating|
        days = ((exact[rating] - now) / 1.day).round
        fuzzed_days = ((fuzzed[rating] - at) / 1.day).round
        assert_in_delta days, fuzzed_days, (days * 0.05) + 3, "rating #{rating}"
      end
      assert fuzzed[2] < fuzzed[3] && fuzzed[3] < fuzzed[4], "Hard < Good < Easy"
    end
  end

  test "preview matches the stored result for the same review" do
    now = Time.zone.parse("2026-01-05 10:00")
    state = review_state(now, stability: 12.0)
    preview = Scheduler.preview(state, now)
    Scheduler::RATINGS.each do |rating|
      assert_equal preview[rating], Scheduler.next(state, rating, now).due
    end
  end

  test "new card learning steps: Again 1 min, Hard 6 min, Good 10 min" do
    now = Time.zone.parse("2026-01-05 10:00")
    preview = Scheduler.preview(Scheduler::State.empty(now), now)
    assert_equal now + 1.minute, preview[1]
    assert_equal now + 6.minutes, preview[2]
    assert_equal now + 10.minutes, preview[3]
    assert_operator preview[4], :>=, now + 1.day
  end

  test "rejects ratings outside 1..4" do
    assert_raises(ArgumentError) { Scheduler.next(Scheduler::State.empty(Time.current), 0) }
    assert_raises(ArgumentError) { Scheduler.next(Scheduler::State.empty(Time.current), 5) }
  end

  private
    def replay(name, steps)
      state = Scheduler::State.empty(Time.iso8601(GOLDEN["start"]))
      steps.each_with_index do |expected, i|
        now = Time.iso8601(expected["at"])
        where = "#{name}[#{i}]"

        preview = Scheduler.preview(state, now, fuzz: false)
        expected_preview = expected["preview"].to_h { |rating, due| [ rating.to_i, Time.iso8601(due) ] }
        assert_equal expected_preview, preview.transform_values(&:to_time), where

        state = Scheduler.next(state, expected["rating"], now, fuzz: false)
        assert_equal Time.iso8601(expected["due"]), state.due.to_time, where
        assert_in_delta expected["stability"], state.stability, expected["stability"] * 1e-5, "#{where} stability"
        assert_in_delta expected["difficulty"], state.difficulty, 1e-5, "#{where} difficulty"
        %w[state scheduled_days learning_steps reps lapses].each do |field|
          assert_equal expected[field], state[field], "#{where} #{field}"
        end
      end
    end

    def review_state(now, stability:)
      Scheduler::State.new(due: now, stability: stability, difficulty: 5.0, elapsed_days: 0, scheduled_days: stability.round,
                           learning_steps: 0, reps: 4, lapses: 0, state: Scheduler::State::REVIEW, last_review_at: now - stability.round.days)
    end
end
