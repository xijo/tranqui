class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :invitations, foreign_key: :created_by_id, dependent: :destroy, inverse_of: :created_by
  has_many :cards, dependent: :destroy
  has_many :tags, dependent: :destroy
  has_many :review_items, through: :cards
  has_many :study_sessions, dependent: :destroy
  has_many :api_tokens, dependent: :delete_all

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :password, length: { minimum: 8 }, allow_nil: true

  before_create -> { self.admin = true }, unless: -> { User.exists? }

  def practice_filter
    PracticeFilter.parse(practice_preferences)
  end
end
