class ReviewLog < ApplicationRecord
  RESULTS = %w[correct accent article typo wrong skipped].freeze

  belongs_to :review_item
  belongs_to :study_session, optional: true

  validates :rating, inclusion: { in: Scheduler::RATINGS }
  validates :result, inclusion: { in: RESULTS }, allow_nil: true
end
