# What a study session practices. Comes from the free-practice form or the home buttons.
# The free-practice choice is stored per user in users.practice_preferences.
class PracticeFilter
  include ActiveModel::Model
  include ActiveModel::Attributes

  MODES = %w[free weak new due].freeze
  # "listen" quizzes the es_de items by ear and replaces es_de when both are chosen.
  DIRECTIONS = %w[de_es es_de cloze conjugation listen].freeze
  DEFAULT_DIRECTIONS = %w[de_es es_de cloze conjugation].freeze
  LIMITS = [ 10, 20, 50 ].freeze
  NEW_LIMIT = 10

  attribute :mode, :string, default: "free"
  attribute :directions, default: -> { DEFAULT_DIRECTIONS.dup }
  attribute :tags, default: -> { [] }
  attribute :lesson_id, :integer
  attribute :limit, :integer, default: 20

  validates :mode, inclusion: { in: MODES }
  validates :limit, numericality: { in: 1..200 }
  validate -> { errors.add(:base, "Wähl mindestens eine Richtung.") if directions.empty? }

  def self.parse(hash)
    new(hash.to_h.stringify_keys.slice(*attribute_names))
  end

  def directions=(values)
    super(Array(values).map(&:to_s) & DIRECTIONS)
  end

  def tags=(values)
    super(Array(values).map { Tag.normalize(it) }.compact_blank.uniq)
  end

  def listen?
    directions.include?("listen")
  end

  # Review item directions to pick from.
  def item_directions
    directions.map { it == "listen" ? "es_de" : it }.uniq
  end

  def to_h
    attributes.compact
  end
end
