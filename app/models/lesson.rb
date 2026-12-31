# A named collection of cards, such as a book chapter or a topic. A card can be in several lessons; its progress
# belongs to the card. Deleting a lesson keeps its cards.
class Lesson < ApplicationRecord
  belongs_to :user
  has_many :lesson_cards, dependent: :delete_all
  has_many :cards, through: :lesson_cards

  normalizes :title, with: ->(title) { title.strip }
  normalizes :description, with: ->(description) { description.strip.presence }

  validates :title, presence: true, uniqueness: { scope: :user_id, message: "gibt es schon" }
  before_create -> { self.position = user.lessons.maximum(:position).to_i + 1 }

  scope :ordered, -> { order(:position, :id) }

  # The lessons last practiced first, as { lesson_id => time }.
  def self.last_reviewed_at
    ReviewLog.joins(review_item: { card: :lesson_cards }).where(lesson_cards: { lesson_id: select(:id) })
      .group("lesson_cards.lesson_id").maximum(:reviewed_at)
  end

  # The lesson practiced most recently that still has new or learning cards. An offer on the home page.
  def self.to_continue
    lessons = where(id: last_reviewed_at.keys).index_by(&:id)
    last_reviewed_at.sort_by { -it.last.to_f }.lazy.map { lessons[it.first] }.find { it.status.unfinished? }
  end

  # Adds cards of the same user and skips those already in the lesson.
  def add_cards(cards)
    ids = user.cards.where(id: cards).pluck(:id)
    LessonCard.insert_all(ids.map { { lesson_id: id, card_id: it } }, unique_by: %i[lesson_id card_id]) if ids.any?
  end

  def review_items
    user.review_items.active.where(card_id: lesson_cards.select(:card_id))
  end

  def status
    @status ||= LearningStatus.new(review_items)
  end

  def last_reviewed_at
    ReviewLog.where(review_item_id: review_items.select(:id)).maximum(:reviewed_at)
  end

  # Swaps places with the neighbouring lesson and renumbers the list. direction: "up" or "down".
  def move!(direction)
    siblings = user.lessons.ordered.to_a
    index = siblings.index(self)
    target = direction == "up" ? index - 1 : index + 1
    return unless target.between?(0, siblings.size - 1)

    siblings[index], siblings[target] = siblings[target], siblings[index]
    transaction { siblings.each.with_index(1) { |lesson, position| lesson.update_column(:position, position) } }
  end
end
