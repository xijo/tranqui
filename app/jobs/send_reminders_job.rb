class SendRemindersJob < ApplicationJob
  def perform
    Reminder.due_users.each { SendReminder.call(user: it) }
  end
end
