# Approves an account waiting after sign-up, or rejects it, which deletes it. It has no data yet.
class Admin::ApprovalsController < Admin::BaseController
  before_action -> { @user = User.pending.find(params[:user_id]) }

  def create
    @user.update!(approved_at: Time.current)
    redirect_to admin_root_path, notice: "#{@user.email} ist freigeschaltet."
  end

  def destroy
    @user.destroy!
    redirect_to admin_root_path, notice: "#{@user.email} ist abgelehnt und gelöscht."
  end
end
