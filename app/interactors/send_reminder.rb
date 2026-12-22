# Sends the practice reminder to every device of a user and drops subscriptions the push service no longer knows.
#
# In:  user
# Out: sent (number of devices reached)
class SendReminder
  include Interactor

  def call
    payload = { title: Reminder::TITLE, body: Reminder::BODY, url: "/" }.to_json
    context.sent = context.user.push_subscriptions.count { deliver(it, payload) }
    context.user.update!(last_reminded_at: Time.current)
  end

  private
    def deliver(subscription, payload)
      WebPush.payload_send(message: payload, endpoint: subscription.endpoint, p256dh: subscription.p256dh,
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
