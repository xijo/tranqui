# One device that receives reminders (Web Push). The endpoint is a secret URL of the browser's push service.
class PushSubscription < ApplicationRecord
  # The server posts to the endpoint, so only the browsers' push services are allowed (no requests to other hosts).
  PUSH_HOSTS = [ "fcm.googleapis.com", "updates.push.services.mozilla.com", "web.push.apple.com", /\A[\w-]+\.notify\.windows\.com\z/ ].freeze

  belongs_to :user

  validates :endpoint, :p256dh, :auth, presence: true
  validates :p256dh, :auth, length: { maximum: 200 }
  validate :endpoint_at_push_service

  def self.push_service?(endpoint)
    uri = URI.parse(endpoint.to_s)
    uri.is_a?(URI::HTTPS) && uri.port == 443 && uri.userinfo.nil? && PUSH_HOSTS.any? { it === uri.host }
  rescue URI::InvalidURIError
    false
  end

  def self.vapid
    { subject: "https://#{ENV.fetch("APP_HOST", "localhost")}", public_key: vapid_keys[:public_key], private_key: vapid_keys[:private_key] }
  end

  def self.public_key
    vapid_keys[:public_key]
  end

  # From the credentials. Tests generate a pair (config/environments/test.rb), as CI has no master key.
  def self.vapid_keys
    Rails.configuration.x.vapid.presence || Rails.application.credentials.vapid || raise("VAPID keys missing in the credentials")
  end

  private
    def endpoint_at_push_service
      errors.add(:endpoint, "ist kein bekannter Push-Dienst") unless self.class.push_service?(endpoint)
    end
end
