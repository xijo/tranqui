class BackupsController < ApplicationController
  def show
    backup = CardBackup.dump(Current.user.cards, progress: params[:progress] == "1")
    send_data JSON.pretty_generate(backup), type: :json, filename: "tranqui-#{Date.current.iso8601}.json"
  end

  MAX_FILE_SIZE = 10.megabytes

  def create
    if params[:file].respond_to?(:size) && params[:file].size > MAX_FILE_SIZE
      return redirect_to settings_path, alert: "Die Datei ist größer als 10 MB."
    end

    result = ImportCards.call(user: Current.user, entries: CardBackup.parse(params[:file]&.read))
    if result.success?
      redirect_to settings_path, notice: helpers.import_summary(result)
    else
      redirect_to settings_path, alert: result.error
    end
  rescue CardBackup::InvalidFile => error
    redirect_to settings_path, alert: error.message
  end
end
