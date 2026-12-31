class Card < ApplicationRecord
  CLOZE_PATTERN = /\{\{.+?\}\}/
  VOCAB_DIRECTIONS = %w[de_es es_de].freeze
  LEECH_LAPSES = 4

  belongs_to :user
  belongs_to :source_card, class_name: "Card", optional: true
  has_many :card_tags, dependent: :delete_all
  has_many :tags, through: :card_tags
  has_many :lesson_cards, dependent: :delete_all
  has_many :lessons, through: :lesson_cards
  has_many :review_items, dependent: :destroy

  enum :kind, { vocab: "vocab", cloze: "cloze", conjugation: "conjugation" }, validate: true

  normalizes :es, :de, with: ->(value) { value.strip }
  normalizes :hint, :notes, with: ->(value) { value.strip.presence }

  before_validation -> { self.kind = self.class.detect_kind(es) }
  validates :es, :de, presence: true
  validate -> { errors.add(:directions, "braucht mindestens eine Richtung") if directions.empty? }, if: :vocab?
  validate -> { conjugation.error&.then { errors.add(:es, it) } }, if: :conjugation?
  before_save :assign_tags, if: -> { @tag_names }
  before_update :mark_edited_locally, if: -> { source_card_id && !syncing }
  after_save :sync_review_items
  before_destroy -> { lesson_cards.remove! }, prepend: true

  scope :active, -> { where(suspended: false) }
  scope :tagged_with_all, ->(names) {
    names = Array(names).map { Tag.normalize(it) }.compact_blank.uniq
    names.empty? ? all : where(id: CardTag.joins(:tag).where(tags: { name: names }).group(:card_id).having("COUNT(*) = ?", names.size).select(:card_id))
  }
  scope :in_lesson, ->(lesson_id) { lesson_id.blank? ? all : where(id: LessonCard.where(lesson_id:).select(:card_id)) }
  scope :search, ->(query) {
    next all if query.blank?
    pattern = "%#{sanitize_sql_like(query.strip)}%"
    where("cards.es LIKE :pattern ESCAPE '\\' OR cards.de LIKE :pattern ESCAPE '\\' OR cards.notes LIKE :pattern ESCAPE '\\'", pattern:)
  }

  # Set by SyncLesson, so that taking over the source's content doesn't count as a local edit.
  attr_accessor :syncing

  def self.detect_kind(es)
    if es.to_s.match?(CLOZE_PATTERN) then "cloze"
    elsif Conjugation.match?(es) then "conjugation"
    else "vocab"
    end
  end

  # "Yo {{tengo}} un perro." -> [[:text, "Yo "], [:gap, "tengo"], [:text, " un perro."]]
  def self.cloze_parts(es)
    es.to_s.split(/(#{CLOZE_PATTERN})/).reject(&:empty?).map do |part|
      part.match?(/\A#{CLOZE_PATTERN}\z/) ? [ :gap, part[2..-3] ] : [ :text, part ]
    end
  end

  # "{{hermanos|hermanas}}" shows as "hermanos".
  def self.first_gap_alternative(gap)
    gap.split("|").first.to_s.strip
  end

  # "el coche; el carro" -> ["el coche", "el carro"]
  def self.alternatives(text)
    text.to_s.split(";").map { it.strip.downcase }.compact_blank
  end

  # What makes two cards duplicates: an equal alternative, for verb tables the same verb and tense.
  def self.duplicate_keys(es)
    detect_kind(es) == "conjugation" ? [ Conjugation.parse(es).key ] : alternatives(es)
  end

  def conjugation
    return unless conjugation?
    @conjugation = nil if @conjugation_es != es
    @conjugation_es = es
    @conjugation ||= Conjugation.parse(es)
  end

  def leech?
    review_items.any? { it.lapses >= LEECH_LAPSES }
  end

  # Vocab directions to quiz. Defaults to both, also when a cloze becomes a vocab card.
  def directions
    @directions || (review_items.map(&:direction) & VOCAB_DIRECTIONS).presence || VOCAB_DIRECTIONS.dup
  end

  def directions=(values)
    @directions = Array(values).map(&:to_s) & VOCAB_DIRECTIONS
  end

  # Spanish text with cloze gaps filled by their first alternative.
  def display_es
    return conjugation.title if conjugation?
    cloze? ? self.class.cloze_parts(es).sum("") { |type, text| type == :gap ? self.class.first_gap_alternative(text) : text } : es
  end

  # What the speaker reads: the Spanish side with filled gaps and alternatives as a list, verb tables row by row.
  def spoken_es
    return conjugation.spoken if conjugation?
    display_es.split(";").map(&:strip).compact_blank.join(", ")
  end

  # Only the user's own lessons, so a form or an MCP call cannot add a card to someone else's lesson. Goes through
  # Lesson#add_cards and #remove_cards, so subscribed lessons remember what was taken out.
  def lesson_ids=(ids)
    wanted = user.lessons.where(id: Array(ids).compact_blank).pluck(:id)
    return super(wanted) if new_record?

    current = lesson_cards.pluck(:lesson_id)
    lesson_cards.where(lesson_id: current - wanted).remove!
    user.lessons.where(id: wanted - current).each { it.add_cards([ self ]) }
    lesson_cards.reset
    lessons.reset
  end

  def tag_names
    @tag_names || tags.map(&:name).sort
  end

  # Accepts an array or a whitespace/comma separated string.
  def tag_names=(value)
    names = value.is_a?(String) ? value.split(/[\s,]+/) : Array(value)
    @tag_names = names.map { Tag.normalize(it) }.compact_blank.uniq
  end

  private
    def assign_tags
      self.tags = @tag_names.map { user.tags.find_or_create_by!(name: it) }
      @tag_names = nil
    end

    # A copy from a subscribed lesson that the user changed keeps their version: SyncLesson no longer updates it.
    def mark_edited_locally
      directions_changed = vocab? && @directions && @directions.sort != (review_items.map(&:direction) & VOCAB_DIRECTIONS).sort
      self.edited_locally_at = Time.current if directions_changed || %w[es de hint notes].any? { will_save_change_to_attribute?(it) }
    end

    def sync_review_items
      wanted = vocab? ? directions : [ kind ]
      review_items.where.not(direction: wanted).destroy_all
      (wanted - review_items.pluck(:direction)).each { review_items.create!(direction: it) }
      review_items.reset
      @directions = nil
    end
end
