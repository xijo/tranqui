# Admin pages manage all accounts, so they are the one place that queries beyond Current.user.
class Admin::BaseController < ApplicationController
  before_action :require_admin

  private
    def require_admin
      head :not_found unless Current.user.admin?
    end
end
