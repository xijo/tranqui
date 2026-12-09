# FSRS memory state of one review item. Mirrors the ts-fsrs Card shape.
class Scheduler::State < Struct.new(
  :due, :stability, :difficulty, :elapsed_days, :scheduled_days,
  :learning_steps, :reps, :lapses, :state, :last_review_at,
  keyword_init: true
)
  NEW = 0
  LEARNING = 1
  REVIEW = 2
  RELEARNING = 3

  NAMES = { NEW => "new", LEARNING => "learning", REVIEW => "review", RELEARNING => "relearning" }.freeze

  def self.empty(now)
    new(due: now, stability: 0.0, difficulty: 0.0, elapsed_days: 0, scheduled_days: 0,
        learning_steps: 0, reps: 0, lapses: 0, state: NEW, last_review_at: nil)
  end

  def self.from(record)
    new(**members.index_with { |m| record.public_send(m) })
  end
end
