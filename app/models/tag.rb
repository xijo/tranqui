class Tag < ApplicationRecord
  belongs_to :user
  has_many :card_tags, dependent: :delete_all
  has_many :cards, through: :card_tags

  normalizes :name, with: ->(name) { Tag.normalize(name) }
  validates :name, presence: true, uniqueness: { scope: :user_id }

  # "Lektion 4 " -> "lektion-4"
  def self.normalize(name)
    name.to_s.strip.downcase.gsub(/\s+/, "-")
  end
end
