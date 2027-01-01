# A named collection of cards, such as a book chapter or a topic. A card can be in several lessons; its progress
# belongs to the card. Deleting a lesson keeps its cards.
#
# Sharing: a shared lesson has a share_token; anyone with the link sees a preview and can subscribe. A shared lesson can
# also be listed (listed_at), then signed-in users find it under "Geteilte Lektionen" without the link. A subscription is a
# lesson of its own (source_lesson, synced_at) whose cards are copies that SyncLesson keeps up to date.
class Lesson < ApplicationRecord
  SYNC_AFTER = 10.minutes

  belongs_to :user
  belongs_to :source_lesson, class_name: "Lesson", optional: true
  has_many :lesson_cards, dependent: :delete_all
  has_many :cards, through: :lesson_cards
  has_many :exclusions, class_name: "LessonExclusion", dependent: :delete_all

  normalizes :title, with: ->(title) { title.strip }
  normalizes :description, with: ->(description) { description.strip.presence }

  validates :title, presence: true, uniqueness: { scope: :user_id, message: "gibt es schon" }
  before_create -> { self.position = user.lessons.maximum(:position).to_i + 1 }

  scope :ordered, -> { order(:position, :id) }
  scope :shared, -> { where.not(share_token: nil) }
  scope :listed, -> { shared.where.not(listed_at: nil) }
  scope :subscribed, -> { where.not(synced_at: nil) }
  scope :following, -> { subscribed.where(source_lesson_id: shared.select(:id)) }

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

  # Adds cards of the same user and skips those already in the lesson. A copy taken out of a subscribed lesson before
  # follows the source again.
  def add_cards(cards)
    ids = user.cards.where(id: cards).pluck(:id)
    return if ids.empty?

    LessonCard.insert_all(ids.map { { lesson_id: id, card_id: it } }, unique_by: %i[lesson_id card_id])
    exclusions.where(source_card_id: user.cards.where(id: ids).select(:source_card_id)).delete_all
  end

  # Takes cards out of the lesson; the cards stay. Returns the number removed.
  def remove_cards(cards)
    lesson_cards.where(card_id: cards).remove!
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

  def shared?
    share_token.present?
  end

  # Subscribed lessons can't be shared on, so every shared lesson is its author's own.
  def share!
    update!(share_token: SecureRandom.urlsafe_base64(16), shared_at: Time.current) unless shared? || subscribed?
  end

  # Unsharing also takes the lesson out of the list, so sharing it again starts as link-only.
  def unshare!
    update!(share_token: nil, shared_at: nil, listed_at: nil)
  end

  def listed?
    shared? && listed_at.present?
  end

  def list!
    update!(listed_at: Time.current) if shared? && !listed?
  end

  def unlist!
    update!(listed_at: nil)
  end

  # Subscribed, also when the source is gone (the foreign key nullifies source_lesson_id).
  def subscribed?
    synced_at.present?
  end

  # Subscribed and the source is still shared, so syncing brings changes.
  def following?
    subscribed? && source_lesson&.shared? || false
  end

  def sync_due?(now = Time.current)
    following? && synced_at < now - SYNC_AFTER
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
