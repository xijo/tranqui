class StudySession < ApplicationRecord
  REQUEUE_GAP = 4
  MAX_REQUEUES = 2

  belongs_to :user
  has_many :review_logs, dependent: :nullify

  # The item to ask now. Skips items whose card was suspended or deleted since the session started.
  def current_item
    return @current_item if defined?(@current_item)
    @current_item = next_available_item
  end

  # Moves past the current item. "Again" brings it back REQUEUE_GAP positions later, at most MAX_REQUEUES times.
  def advance!(requeue: false)
    item_id = queue[position]
    if requeue && requeue_counts[item_id.to_s].to_i < MAX_REQUEUES
      queue.insert([ position + REQUEUE_GAP, queue.size ].min, item_id)
      requeue_counts[item_id.to_s] = requeue_counts[item_id.to_s].to_i + 1
    end
    self.position += 1
    self.finished_at = Time.current if position >= queue.size
    remove_instance_variable(:@current_item) if defined?(@current_item)
    save!
  end

  def listen?
    Array(filter["directions"]).include?("listen")
  end

  def listening_to?(item)
    listen? && item.es_de?
  end

  def finished?
    finished_at.present?
  end

  def progress
    queue.empty? ? 1.0 : position.fdiv(queue.size)
  end

  def good_count
    review_logs.where(rating: 3..).count
  end

  # Cards rated "Again" at least once in this session.
  def struggled_cards
    user.cards.where(id: ReviewItem.where(id: review_logs.where(rating: 1).select(:review_item_id)).select(:card_id))
  end

  private
    def next_available_item
      items = user.review_items.active.where(id: queue.drop(position)).index_by(&:id)
      (position...queue.size).each do |index|
        next unless (item = items[queue[index]])
        update!(position: index) if index != position
        return item
      end
      update!(position: queue.size, finished_at: finished_at || Time.current)
      nil
    end
end
