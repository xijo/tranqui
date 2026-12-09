class Invitation < ApplicationRecord
  VALIDITY = 14.days

  belongs_to :created_by, class_name: "User"
  belongs_to :used_by, class_name: "User", optional: true

  has_secure_token :token, length: 32

  before_validation -> { self.expires_at ||= VALIDITY.from_now }, on: :create

  scope :usable, -> { where(used_at: nil).where(expires_at: Time.current..) }

  def self.find_usable(token)
    usable.find_by(token: token) if token.present?
  end

  def used?
    used_at.present?
  end

  def expired?
    expires_at.past?
  end

  def redeem!(user)
    update!(used_at: Time.current, used_by: user)
  end
end
