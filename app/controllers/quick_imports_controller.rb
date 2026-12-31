class QuickImportsController < ApplicationController
  MAX_LINES = 1000

  before_action :set_lessons

  def new
    @tags = params[:tags].to_s
  end

  def create
    if params[:text].to_s.lines.size > MAX_LINES
      return redirect_to again_path, alert: "Höchstens #{MAX_LINES} Zeilen auf einmal."
    end

    entries = QuickImport.parse(params[:text]).filter_map(&:entry).map { it.merge(tags: params[:tags].to_s) }
    return redirect_to again_path, alert: "Keine gültige Zeile." if entries.empty?

    result = ImportCards.call(user: Current.user, entries:, lesson: @lesson)
    summary = helpers.import_summary(result)
    summary += " Die Karten sind jetzt in „#{@lesson.title}“." if @lesson && (result.created + result.skipped).any?
    redirect_to again_path, notice: summary
  end

  private
    def set_lessons
      @lessons = Current.user.lessons.ordered
      @lesson = @lessons.find { it.id == params[:lesson_id].to_i }
    end

    def again_path
      new_quick_import_path(tags: params[:tags].presence, lesson_id: @lesson&.id)
    end
end
