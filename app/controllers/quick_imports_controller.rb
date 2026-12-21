class QuickImportsController < ApplicationController
  def new
    @tags = params[:tags].to_s
  end

  def create
    entries = QuickImport.parse(params[:text]).filter_map(&:entry).map { it.merge(tags: params[:tags].to_s) }
    return redirect_to new_quick_import_path(tags: params[:tags].presence), alert: "Keine gültige Zeile." if entries.empty?

    result = ImportCards.call(user: Current.user, entries:)
    redirect_to new_quick_import_path(tags: params[:tags].presence), notice: helpers.import_summary(result)
  end
end
