class RegistrationsController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { redirect_to new_registration_path, alert: "Zu viele Versuche. Bitte später noch mal." }

  before_action :set_invitation

  def new
    @user = User.new
  end

  def create
    result = RegisterUser.call(params: params.expect(user: [ :email, :password, :password_confirmation ]), invitation: @invitation)
    @user = result.user

    if result.success?
      start_new_session_for @user
      @user.approved? ? redirect_to(root_path, notice: "Willkommen bei Tranqui!") : redirect_to(approval_path)
    else
      render :new, status: :unprocessable_content
    end
  end

  private
    def set_invitation
      @invitation = Invitation.find_usable(params[:invitation])
    end
end
