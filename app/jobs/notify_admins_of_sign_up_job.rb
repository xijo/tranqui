# Tells the admins' devices that an account waits for approval. Without the email, as it shows on the lock screen.
class NotifyAdminsOfSignUpJob < ApplicationJob
  def perform
    subscriptions = PushSubscription.where(user: User.active.where(admin: true)).to_a
    PushNotification.new(title: "Tranqui", body: "Neue Anmeldung wartet auf Freischaltung.", url: "/admin", kind: "admin").deliver(subscriptions)
  end
end
