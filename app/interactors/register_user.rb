# Creates an account. With an invitation (used up here) or as the first account it is approved at once,
# otherwise it waits for an admin, who gets a push notice.
#
# In:  params (email, password, password_confirmation), invitation (optional)
# Out: user; fails when the user is invalid or the invitation was used in the meantime
class RegisterUser
  include Interactor

  def call
    context.user = User.new(context.params)
    context.user.approved_at = Time.current if context.invitation
    User.transaction do
      context.fail! unless context.user.save
      next if context.invitation.nil? || context.invitation.redeem!(context.user)

      context.user.errors.add(:base, "Die Einladung wurde gerade schon benutzt.")
      raise ActiveRecord::Rollback
    end
    context.fail! if context.user.errors.any?
    NotifyAdminsOfSignUpJob.perform_later unless context.user.approved?
  end
end
