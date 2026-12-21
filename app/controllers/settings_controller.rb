class SettingsController < ApplicationController
  def show
    @api_tokens = Current.user.api_tokens.order(created_at: :desc)
  end
end
