class SettingsController < ApplicationController
  def show
    @api_tokens = Current.user.api_tokens.order(created_at: :desc)
  end

  def update
    Current.user.update!(params.expect(user: [ :speak_answers ]))
    redirect_to settings_path, notice: "Gespeichert."
  end
end
