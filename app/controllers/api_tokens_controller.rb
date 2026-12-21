class ApiTokensController < ApplicationController
  # The plain token exists only in this response, so it is rendered as a stream into the settings page.
  def create
    api_token = Current.user.api_tokens.new(params.expect(api_token: [ :name ]))
    status = api_token.save ? :ok : :unprocessable_content
    render turbo_stream: turbo_stream.replace("api_tokens", partial: "settings/api_tokens",
      locals: { api_tokens: Current.user.api_tokens.order(created_at: :desc), api_token: }), status:
  end

  def destroy
    Current.user.api_tokens.find(params[:id]).destroy
    redirect_to settings_path, notice: "Token widerrufen."
  end
end
