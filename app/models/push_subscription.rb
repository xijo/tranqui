# One device that receives reminders (Web Push). The endpoint is a secret URL of the browser's push service.
class PushSubscription < ApplicationRecord
  belongs_to :user

  validates :endpoint, :p256dh, :auth, presence: true
  validates :endpoint, format: { with: %r{\Ahttps://\S+\z} }

  def self.vapid
    keys = Rails.application.credentials.vapid
    { subject: "https://#{ENV.fetch("APP_HOST", "localhost")}", public_key: keys[:public_key], private_key: keys[:private_key] }
  end

  def self.public_key
    Rails.application.credentials.vapid[:public_key]
  end
end
