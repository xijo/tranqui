# Creates an account and redeems the invitation it was created with.
#
# In:  params (email_address, password, password_confirmation), invitation (optional)
# Out: user; fails when the user is invalid
class RegisterUser
  include Interactor

  def call
    context.user = User.new(context.params)
    saved = User.transaction do
      context.user.save && (context.invitation.nil? || context.invitation.redeem!(context.user))
    end
    context.fail! unless saved
  end
end
