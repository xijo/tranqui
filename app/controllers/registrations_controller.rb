class RegistrationsController < ApplicationController
  allow_unauthenticated_access
  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { redirect_to new_registration_path, alert: "Zu viele Versuche. Bitte später noch mal." }

  before_action :set_invitation
  before_action :require_open_registration

  def new
    @user = User.new
  end

  def create
    @user = User.new(params.expect(user: [ :email_address, :password, :password_confirmation ]))
    saved = User.transaction do
      @user.save && (@invitation.nil? || @invitation.redeem!(@user))
    end

    if saved
      start_new_session_for @user
      redirect_to root_path, notice: "Willkommen bei Tranqui!"
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
    def set_invitation
      @invitation = Invitation.find_usable(params[:invitation])
    end

    def require_open_registration
      render :closed, status: :forbidden unless Registration.open? || @invitation
    end
end
