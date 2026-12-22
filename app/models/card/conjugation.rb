# A verb table stored in the es field: "tener (presente): tengo, tienes, tiene, tenemos, tenéis, tienen".
# Six forms in the order of PERSONS. "-" leaves a person out (e.g. vosotros), "|" separates alternative forms.
class Card::Conjugation
  PATTERN = /\A(?<verb>[^(){};:=]+?)\s*\((?<tense>[^()]+)\)\s*:(?<forms>.*)\z/m
  PERSONS = [ "yo", "tú", "él/ella", "nosotros", "vosotros", "ellos/ellas" ].freeze
  SKIP = /\A[-–—]?\z/

  attr_reader :verb, :tense, :forms

  def self.match?(es)
    es.to_s.match?(PATTERN)
  end

  def self.parse(es)
    match = PATTERN.match(es.to_s.strip) or return
    new(match[:verb].strip, match[:tense].strip, match[:forms].split(",").map(&:strip))
  end

  def self.format(verb:, tense:, forms:)
    "#{verb.strip} (#{tense.strip}): #{forms.map { it.to_s.strip.presence || "-" }.join(", ")}"
  end

  def initialize(verb, tense, forms)
    @verb = verb
    @tense = tense
    @forms = forms.map { it.match?(SKIP) ? nil : it }
  end

  def error
    if forms.size != PERSONS.size then "braucht #{PERSONS.size} Formen, durch Komma getrennt (#{forms.size} gefunden)"
    elsif rows.empty? then "braucht mindestens eine Form"
    end
  end

  # [["yo", "tengo"], …] without the persons left out.
  def rows
    PERSONS.zip(forms).select { |_, form| form }
  end

  def title
    "#{verb} (#{tense})"
  end

  # Same verb and tense is a duplicate, whatever the forms.
  def key
    title.downcase
  end

  def spoken
    rows.map { |person, form| "#{person.split("/").first} #{Card.first_gap_alternative(form)}" }.join(", ")
  end
end
