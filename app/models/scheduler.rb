# Spaced-repetition scheduling. The rest of the app only talks to this interface.
#
# Memory model: FSRS-6 via fsrs-rs (nagori-fsrs), default weights.
# Scheduling policy (learning steps, rounding, fuzz, button ordering) follows ts-fsrs 5.x,
# which the prototype used. See docs/DECISIONS.md.
module Scheduler
  RETENTION = 0.9
  MAXIMUM_INTERVAL = 36500 # days
  LEARNING_STEPS = [ 1.minute, 10.minutes ].freeze
  RELEARNING_STEPS = [ 10.minutes ].freeze
  RATINGS = (1..4)

  module_function

  def fsrs
    @fsrs ||= Nagori::FSRS.new
  end

  # Returns the new Scheduler::State after rating the item at `now`.
  def next(item_state, rating, now = Time.current, fuzz: true)
    rating = Integer(rating)
    raise ArgumentError, "rating must be 1..4, got #{rating}" unless RATINGS.cover?(rating)
    Review.new(item_state, now, fuzz:).result(rating)
  end

  # Returns { 1 => due, 2 => due, 3 => due, 4 => due }.
  def preview(item_state, now = Time.current, fuzz: true)
    review = Review.new(item_state, now, fuzz:)
    RATINGS.index_with { |rating| review.result(rating).due }
  end
end
