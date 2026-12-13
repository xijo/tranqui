require "rails_helper"

RSpec.describe Scheduler do
  golden = JSON.parse(Rails.root.join("spec/fixtures/files/fsrs/golden.json").read)

  def review_state(now, stability:)
    Scheduler::State.new(due: now, stability: stability, difficulty: 5.0, elapsed_days: 0, scheduled_days: stability.round,
                         learning_steps: 0, reps: 4, lapses: 0, state: Scheduler::State::REVIEW, last_review_at: now - stability.round.days)
  end

  # ts-fsrs adds intervals as fixed 24h blocks; we add calendar days in Time.zone. UTC makes both agree.
  describe "golden values from ts-fsrs without fuzz" do
    around { |example| Time.use_zone("UTC") { example.run } }

    golden["sequences"].each do |name, steps|
      it "matches #{name}" do
        state = Scheduler::State.empty(Time.iso8601(golden["start"]))
        steps.each_with_index do |expected, i|
          now = Time.iso8601(expected["at"])
          step = "#{name}[#{i}]"

          preview = described_class.preview(state, now, fuzz: false)
          expected_preview = expected["preview"].to_h { |rating, due| [ rating.to_i, Time.iso8601(due) ] }
          expect(preview.transform_values(&:to_time)).to eq(expected_preview), step

          state = described_class.next(state, expected["rating"], now, fuzz: false)
          expect(state.due.to_time).to eq(Time.iso8601(expected["due"])), step
          expect(state.stability).to be_within(expected["stability"] * 1e-5).of(expected["stability"]), "#{step} stability"
          expect(state.difficulty).to be_within(1e-5).of(expected["difficulty"]), "#{step} difficulty"
          %w[state scheduled_days learning_steps reps lapses].each do |field|
            expect(state[field]).to eq(expected[field]), "#{step} #{field}"
          end
        end
      end
    end
  end

  it "uses calendar days in the local time zone across DST" do
    now = Time.zone.parse("2026-03-20 10:00")
    due = described_class.next(review_state(now, stability: 20.0), 3, now, fuzz: false).due
    expect(due.to_date).to be > Date.new(2026, 3, 29)
    expect([ due.hour, due.min ]).to eq([ 10, 0 ])
  end

  it "keeps fuzzed intervals within the ts-fsrs fuzz range and in button order" do
    now = Time.zone.parse("2026-01-05 10:00")
    state = review_state(now, stability: 40.0)
    exact = described_class.preview(state, now, fuzz: false)

    50.times do |i|
      at = now + i.minutes
      fuzzed = described_class.preview(state, at)
      [ 2, 3, 4 ].each do |rating|
        days = ((exact[rating] - now) / 1.day).round
        fuzzed_days = ((fuzzed[rating] - at) / 1.day).round
        expect(fuzzed_days).to be_within((days * 0.05) + 3).of(days), "rating #{rating}"
      end
      expect(fuzzed[2]).to be < fuzzed[3]
      expect(fuzzed[3]).to be < fuzzed[4]
    end
  end

  it "previews the same due date that a review stores" do
    now = Time.zone.parse("2026-01-05 10:00")
    state = review_state(now, stability: 12.0)
    preview = described_class.preview(state, now)
    Scheduler::RATINGS.each do |rating|
      expect(described_class.next(state, rating, now).due).to eq(preview[rating])
    end
  end

  it "uses learning steps for new cards: Again 1 min, Hard 6 min, Good 10 min" do
    now = Time.zone.parse("2026-01-05 10:00")
    preview = described_class.preview(Scheduler::State.empty(now), now)
    expect(preview.values_at(1, 2, 3)).to eq([ now + 1.minute, now + 6.minutes, now + 10.minutes ])
    expect(preview[4]).to be >= now + 1.day
  end

  it "rejects ratings outside 1..4" do
    expect { described_class.next(Scheduler::State.empty(Time.current), 0) }.to raise_error(ArgumentError)
    expect { described_class.next(Scheduler::State.empty(Time.current), 5) }.to raise_error(ArgumentError)
  end
end
