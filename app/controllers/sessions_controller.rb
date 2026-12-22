class SessionsController < ApplicationController
  allow_unauthenticated_access only: %i[ new create ]
  allow_unapproved_access only: :destroy
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Zu viele Versuche. Bitte später noch mal." }

  def new
  end

  def create
    user = User.authenticate_by(params.permit(:email, :password))
    if user&.blocked?
      redirect_to new_session_path, alert: "Dieses Konto ist gesperrt."
    elsif user
      start_new_session_for user
      redirect_to after_authentication_url
    else
      redirect_to new_session_path, alert: "E-Mail oder Passwort stimmt nicht."
    end
  end

  def destroy
    terminate_session
    redirect_to new_session_path, status: :see_other
  end
end
