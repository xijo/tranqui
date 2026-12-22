class Invitation < ApplicationRecord
  VALIDITY = 14.days

  # Without created_by, it was created on the console (bin/rails invitations:create).
  belongs_to :created_by, class_name: "User", optional: true
  belongs_to :used_by, class_name: "User", optional: true

  has_secure_token :token, length: 32

  normalizes :note, with: ->(note) { note.strip.presence }
  validates :note, length: { maximum: 100 }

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

  # Atomic, so two sign-ups racing for one link cannot both succeed. Returns false when the link is no longer usable.
  def redeem!(user)
    self.class.usable.where(id:).update_all(used_at: Time.current, used_by_id: user.id) == 1
  end
end
