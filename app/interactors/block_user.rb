# Locks a user out: no sign-in, no MCP, no reminders. Cards and progress stay, so unblocking restores the account.
#
# In:  user, by (the admin)
# Out: fails with error for the admin's own account
class BlockUser
  include Interactor

  def call
    user = context.user
    context.fail!(error: "Du kannst dich nicht selbst sperren.") if user == context.by

    User.transaction do
      user.update!(blocked_at: Time.current)
      user.sessions.delete_all
      user.api_tokens.delete_all
      user.push_subscriptions.delete_all
      user.invitations.usable.delete_all
    end
  end
end
