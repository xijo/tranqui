class PushSubscriptionsController < ApplicationController
  allow_unauthenticated_access only: :off
  skip_forgery_protection only: :off
  rate_limit to: 20, within: 1.minute, only: :off, with: -> { head :too_many_requests }

  # Called by the settings page after the browser subscribed. The first device turns reminders on.
  def create
    endpoint = params.expect(:endpoint)
    # A device that switches accounts keeps its endpoint, so the old owner's row has to go.
    PushSubscription.where(endpoint:).where.not(user: Current.user).delete_all

    subscription = Current.user.push_subscriptions.find_or_initialize_by(endpoint:)
    subscription.update!(p256dh: params.dig(:keys, :p256dh), auth: params.dig(:keys, :auth), user_agent: request.user_agent)
    Current.user.reminder_rhythm = "daily" if Current.user.reminder_rhythm == "off"
    Current.user.time_zone = params[:time_zone] if TZInfo::Timezone.all_identifiers.include?(params[:time_zone])
    Current.user.save!
    render_settings
  rescue ActiveRecord::RecordInvalid
    head :unprocessable_content
  end

  def destroy
    Current.user.push_subscriptions.where(endpoint: params.expect(:endpoint)).destroy_all
    render_settings
  end

  # The "Ausschalten" action of a reminder, sent by the service worker. Knowing the endpoint is the authentication.
  def off
    PushSubscription.find_by(endpoint: params.expect(:endpoint))&.user&.update!(reminder_rhythm: "off")
    head :no_content
  end

  private
    def render_settings
      render turbo_stream: turbo_stream.replace("practice_settings", partial: "settings/practice", locals: { user: Current.user })
    end
end
