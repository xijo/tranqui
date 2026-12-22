# Sends the practice reminder to every device of a user.
#
# In:  user
# Out: sent (number of devices reached)
class SendReminder
  include Interactor

  def call
    notification = PushNotification.new(title: Reminder::TITLE, body: Reminder::BODY, url: "/", kind: "reminder")
    context.sent = notification.deliver(context.user.push_subscriptions.to_a)
    context.user.update!(last_reminded_at: Time.current)
  end
end
