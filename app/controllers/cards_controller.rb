class CardsController < ApplicationController
  PER_PAGE = 50

  before_action :set_card, only: %i[ edit update destroy ]
  before_action :set_study_session, only: %i[ edit update destroy ]

  def index
    @query = params[:q].to_s
    @tags = Array(params[:tags]).compact_blank
    @page = [ params[:page].to_i, 1 ].max
    @lessons = Current.user.lessons.ordered
    @lesson = @lessons.find { it.id == params[:lesson_id].to_i }
    cards = Current.user.cards.search(@query).merge(Card.tagged_with_all(@tags)).merge(Card.in_lesson(@lesson&.id))
    @total = cards.count
    @cards = cards.includes(:tags).order(id: :desc).offset((@page - 1) * PER_PAGE).limit(PER_PAGE)
    @more = @total > @page * PER_PAGE
    @all_tags = Current.user.tags.order(:name)
  end

  def edit
  end

  def update
    if @card.update(card_params)
      render_changed
    else
      render :edit, formats: :html, status: :unprocessable_content
    end
  end

  def destroy
    @card.destroy!
    render_changed
  end

  private
    def set_card
      @card = Current.user.cards.find(params[:id])
    end

    # Set when the modal was opened from a study session.
    def set_study_session
      @study_session = Current.user.study_sessions.find(params[:study_session_id]) if params[:study_session_id].present?
    end

    def card_params
      params.expect(card: [ :es, :de, :hint, :notes, :tag_names, :suspended, directions: [], lesson_ids: [] ])
    end

    # Closes the modal and updates the card row or the study session it was opened from.
    def render_changed
      render turbo_stream: [
        turbo_stream.replace("modal", helpers.turbo_frame_tag("modal")),
        if @study_session
          turbo_stream.replace(@study_session, partial: "study_sessions/frame", locals: { study_session: @study_session })
        elsif @card.destroyed?
          turbo_stream.remove(@card)
        else
          turbo_stream.replace(@card, partial: "cards/card", locals: { card: @card })
        end
      ]
    end
end
