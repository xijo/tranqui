class User < ApplicationRecord
  # "system" follows the device's light or dark setting.
  COLOR_SCHEMES = %w[system light dark].freeze

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :invitations, foreign_key: :created_by_id, dependent: :destroy, inverse_of: :created_by
  has_many :cards, dependent: :destroy
  has_many :tags, dependent: :destroy
  has_many :lessons, dependent: :destroy
  has_many :review_items, through: :cards
  has_many :study_sessions, dependent: :destroy
  has_many :api_tokens, dependent: :delete_all
  has_many :push_subscriptions, dependent: :delete_all

  scope :unblocked, -> { where(blocked_at: nil) }
  scope :pending, -> { unblocked.where(approved_at: nil) }
  scope :active, -> { unblocked.where.not(approved_at: nil) }

  normalizes :email, with: ->(e) { e.strip.downcase }

  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8 }, allow_nil: true
  validates :color_scheme, inclusion: { in: COLOR_SCHEMES }
  validates :reminder_rhythm, inclusion: { in: Reminder::RHYTHMS }
  validates :reminder_time, format: { with: /\A([01]\d|2[0-3]):[0-5]\d\z/ }
  validates :time_zone, inclusion: { in: ->(_) { TZInfo::Timezone.all_identifiers } }
  validate -> { errors.add(:reminder_weekdays, "braucht mindestens einen Tag") if reminder_weekdays.empty? },
    if: -> { reminder_rhythm == "weekdays" }

  # Only an approved first account (console invitation) becomes admin, so a stranger cannot claim a new server.
  before_create -> { self.admin = true }, if: -> { approved? && !User.exists? }
  before_validation -> { self.reminder_weekdays = [ 1 ] },
    if: -> { reminder_rhythm_changed? && reminder_rhythm == "weekdays" && reminder_weekdays.empty? }

  # Weekday numbers as in Date#wday, 0 is Sunday.
  def reminder_weekdays=(values)
    super(Array(values).compact_blank.map(&:to_i).select { it.between?(0, 6) }.uniq.sort)
  end

  def blocked?
    blocked_at.present?
  end

  def approved?
    approved_at.present?
  end

  def practice_filter
    PracticeFilter.parse(practice_preferences)
  end
end
