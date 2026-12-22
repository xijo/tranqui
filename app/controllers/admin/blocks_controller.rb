class Admin::BlocksController < Admin::BaseController
  before_action -> { @user = User.find(params[:user_id]) }

  def create
    result = BlockUser.call(user: @user, by: Current.user)
    redirect_to admin_root_path, result.success? ? { notice: "#{@user.email} ist gesperrt." } : { alert: result.error }
  end

  def destroy
    @user.update!(blocked_at: nil)
    redirect_to admin_root_path, notice: "#{@user.email} ist entsperrt."
  end
end
