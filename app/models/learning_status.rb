# How far a set of cards has come: new (never practiced), secure (every direction in review with a stability of at least
# SECURE_DAYS) or learning (everything in between). Counts cards, not review items. Takes a review item scope.
class LearningStatus
  SECURE_DAYS = 21

  # "Secure" for a review item, and for the state a review log recorded after the review (see ProgressHistory).
  SECURE_SQL = "CASE WHEN review_items.state = #{Scheduler::State::REVIEW} AND review_items.stability >= #{SECURE_DAYS} THEN 1 ELSE 0 END".freeze
  SECURE_AFTER_SQL = "(review_logs.state_after = #{Scheduler::State::REVIEW} AND review_logs.stability_after >= #{SECURE_DAYS})".freeze

  attr_reader :new, :learning, :secure

  def initialize(review_items)
    rows = review_items.group(:card_id).pluck(Arel.sql("MAX(review_items.state)"), Arel.sql("MIN(#{SECURE_SQL})"))
    buckets = rows.map { |max_state, secure| max_state == Scheduler::State::NEW ? :new : (secure == 1 ? :secure : :learning) }.tally
    @new, @learning, @secure = buckets.values_at(:new, :learning, :secure).map(&:to_i)
  end

  def total
    new + learning + secure
  end

  def unfinished?
    (new + learning).positive?
  end

  # Share of each bucket in percent, for the progress bar.
  def percent(bucket)
    total.zero? ? 0 : (public_send(bucket) * 100.0 / total).round(1)
  end
end
