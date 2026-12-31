class ReviewItem < ApplicationRecord
  belongs_to :card
  has_many :review_logs, dependent: :delete_all

  enum :direction, { de_es: "de_es", es_de: "es_de", cloze: "cloze", conjugation: "conjugation" }, validate: true

  attribute :due, default: -> { Time.current }

  scope :unseen, -> { where(state: Scheduler::State::NEW) }
  scope :seen, -> { where.not(state: Scheduler::State::NEW) }
  scope :due_by, ->(time) { seen.where(due: ..time) }
  scope :active, -> { joins(:card).merge(Card.active) }

  def new?
    state == Scheduler::State::NEW
  end

  def scheduler_state
    Scheduler::State.from(self)
  end

  # { 1 => due, 2 => due, 3 => due, 4 => due }
  def preview(now = Time.current)
    Scheduler.preview(scheduler_state, now)
  end

  def review!(rating, answer: nil, result: nil, now: Time.current, study_session: nil)
    next_state = Scheduler.next(scheduler_state, rating, now)
    transaction do
      update!(next_state.to_h)
      review_logs.create!(rating:, answer:, result:, reviewed_at: now, study_session:,
                          state_after: next_state.state, stability_after: next_state.stability)
    end
  end
end
