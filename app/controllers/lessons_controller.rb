class LessonsController < ApplicationController
  before_action :set_lesson, only: %i[ show edit update destroy move ]

  def index
    @lessons = Current.user.lessons.ordered
    @last_reviewed_at = @lessons.last_reviewed_at
    @tags = Current.user.tags.joins(:card_tags).distinct.order(:name)
  end

  def show
    SyncLesson.call(lesson: @lesson) if @lesson.sync_due?
    @stats = PracticeStats.new(Current.user, lesson: @lesson)
    @cards = @lesson.cards.includes(:tags).order("lesson_cards.id")
  end

  def new
    @lesson = Current.user.lessons.new
  end

  def create
    result = CreateLesson.call(user: Current.user, attributes: params.fetch(:lesson, {}).permit(:title, :description), tag: params[:tag])
    if result.success?
      redirect_to result.lesson, notice: "Lektion angelegt."
    elsif params[:tag].present?
      redirect_to lessons_path, alert: result.error
    else
      @lesson = result.lesson
      render :new, status: :unprocessable_content
    end
  end

  def edit
  end

  def update
    if @lesson.update(params.expect(lesson: %i[ title description ]))
      redirect_to @lesson, notice: "Gespeichert."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @lesson.destroy!
    redirect_to lessons_path, notice: "Lektion gelöscht. Die Karten bleiben."
  end

  def move
    @lesson.move!(params[:direction])
    redirect_to lessons_path
  end

  private
    def set_lesson
      @lesson = Current.user.lessons.find(params[:id])
    end
end
