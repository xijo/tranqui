# One Web Push message. Delivers to subscriptions and drops those the push service no longer knows.
class PushNotification
  # kind "reminder" adds the action that switches reminders off (service worker).
  def initialize(title:, body:, url:, kind:)
    @payload = { title:, body:, url:, kind: }.to_json
  end

  # Returns the number of devices reached.
  def deliver(subscriptions)
    subscriptions.count { deliver_to(it) }
  end

  private
    def deliver_to(subscription)
      WebPush.payload_send(message: @payload, endpoint: subscription.endpoint, p256dh: subscription.p256dh,
        auth: subscription.auth, vapid: PushSubscription.vapid, ttl: 4.hours.to_i, urgency: "normal")
      true
    rescue WebPush::ExpiredSubscription, WebPush::InvalidSubscription
      subscription.destroy
      false
    rescue WebPush::Error, SocketError, Timeout::Error, Errno::ECONNREFUSED => error
      Rails.logger.warn("Push to subscription #{subscription.id} failed: #{error.class}")
      false
    end
end
