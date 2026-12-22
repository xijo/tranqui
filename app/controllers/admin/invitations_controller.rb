class Admin::InvitationsController < Admin::BaseController
  def create
    invitation = Current.user.invitations.new(params.expect(invitation: [ :note ]))
    if invitation.save
      redirect_to admin_root_path(anchor: "invitations"), notice: "Einladung erstellt. Schick den Link an die Person."
    else
      redirect_to admin_root_path(anchor: "invitations"), alert: invitation.errors.full_messages.to_sentence
    end
  end

  def destroy
    Invitation.find(params[:id]).destroy
    redirect_to admin_root_path(anchor: "invitations"), notice: "Einladung gelöscht."
  end
end
