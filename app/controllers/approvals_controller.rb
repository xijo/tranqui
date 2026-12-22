# The waiting page for an account that an admin has not approved yet.
class ApprovalsController < ApplicationController
  allow_unapproved_access

  def show
    redirect_to root_path if Current.user.approved?
  end
end
