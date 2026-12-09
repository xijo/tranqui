class ReviewLog < ApplicationRecord
  RESULTS = %w[correct accent article typo wrong skipped].freeze

  belongs_to :review_item

  validates :rating, inclusion: { in: Scheduler::RATINGS }
  validates :result, inclusion: { in: RESULTS }, allow_nil: true
end
