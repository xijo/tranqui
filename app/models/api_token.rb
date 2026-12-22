# Bearer token for the MCP endpoint. Only the SHA256 digest is stored; the plain token exists right after create.
class ApiToken < ApplicationRecord
  PREFIX = "tq_"
  TOUCH_INTERVAL = 1.minute

  belongs_to :user

  attr_reader :token

  normalizes :name, with: ->(name) { name.strip }
  validates :name, presence: true, length: { maximum: 60 }

  before_validation :generate_token, on: :create

  def self.digest(token)
    OpenSSL::Digest::SHA256.hexdigest(token.to_s)
  end

  # Returns the token's record and notes the use, or nil.
  def self.authenticate(token, now: Time.current)
    return if token.blank?

    joins(:user).merge(User.active).find_by(token_digest: digest(token))&.tap { it.used!(now) }
  end

  def used!(now = Time.current)
    update_column(:last_used_at, now) if last_used_at.nil? || last_used_at < now - TOUCH_INTERVAL
  end

  private
    def generate_token
      @token = PREFIX + SecureRandom.base58(32)
      self.token_digest = self.class.digest(@token)
    end
end
