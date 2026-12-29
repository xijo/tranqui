class SettingsController < ApplicationController
  def show
    @api_tokens = Current.user.api_tokens.order(created_at: :desc)
  end

  def update
    user = Current.user
    saved = user.update(params.expect(user: [ :speak_answers, :color_scheme, :reminder_rhythm, :reminder_time, reminder_weekdays: [] ]))
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace("practice_settings", partial: "settings/practice", locals: { user: }),
          status: saved ? :ok : :unprocessable_content
      end
      format.html { redirect_to settings_path, saved ? { notice: "Gespeichert." } : { alert: user.errors.full_messages.to_sentence } }
    end
  end
end
