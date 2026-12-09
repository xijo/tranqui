class InvitationsController < ApplicationController
  before_action :require_admin

  def index
    @invitations = Current.user.invitations.order(created_at: :desc)
  end

  def create
    Current.user.invitations.create!
    redirect_to invitations_path, notice: "Einladung erstellt."
  end

  def destroy
    Current.user.invitations.find(params[:id]).destroy
    redirect_to invitations_path, notice: "Einladung gelöscht."
  end

  private
    def require_admin
      head :not_found unless Current.user.admin?
    end
end
