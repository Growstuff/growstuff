# frozen_string_literal: true

# What a program read on the photos of a seed's packet, waiting for the seed's owner to accept or dismiss it.
# Kept in the seed's `suggestions` as { facts: { field => value }, comment: anything the owner should know about
# them, such as the packet contradicting itself, by: the program, at: when }. Once the owner
# has decided, the facts are emptied and the rest stays, so the packet is not read again.
class SeedSuggestions
  # What the owner is asked about, and the fields each is made of.
  GROUPS = {
    'variety'      => %w(variety),
    'batch_number' => %w(batch_number),
    'brand'        => %w(brand),
    'barcode'      => %w(barcode),
    'quantity'     => %w(quantity),
    'sow_months'   => %w(sow_months),
    'how_to_sow'   => %w(how_to_sow),
    'germination'  => %w(germination_days_min germination_days_max),
    'maturity'     => %w(days_until_maturity_min days_until_maturity_max),
    'row_spacing'  => %w(row_spacing),
    'plant_before' => %w(plant_before_year),
    'heirloom'     => %w(heirloom),
    'organic'      => %w(organic),
    'gmo'          => %w(gmo),
    'hardiness'    => %w(hardiness)
  }.freeze
  FIELDS = GROUPS.values.flatten.freeze
  COMMENT_LENGTH = 300

  class << self
    # Suggestions as they may be kept: only the fields above, and only values the seed can have.
    def clean(given, seed)
      given = given.to_h.deep_stringify_keys
      facts = given['facts'].is_a?(Hash) ? given['facts'].slice(*FIELDS) : {}
      { 'facts'   => facts.select { |field, value| possible?(seed, field, value) },
        'comment' => given['comment'].to_s.squish.truncate(COMMENT_LENGTH, separator: ' '),
        'by'      => given['by'].to_s.first(100),
        'at'      => Time.current.iso8601 }
    end

    def unknown?(value)
      value.blank? || value == 'unknown'
    end

    private

    def possible?(seed, field, value)
      return false if unknown?(value) || !plain?(field, value)

      trial = seed.dup
      trial.assign_attributes(field => value)
      trial.validate
      trial.errors.exclude?(field)
    end

    # Months are a list; everything else is one piece of text or a number.
    def plain?(field, value)
      return value.is_a?(Array) && value.all?(Integer) if field == 'sow_months'

      value.is_a?(String) || value.is_a?(Integer)
    end
  end

  attr_reader :seed

  delegate :any?, to: :groups

  def initialize(seed)
    @seed = seed
  end

  def by
    seed.suggestions&.dig('by').presence
  end

  def comment
    seed.suggestions&.dig('comment').presence
  end

  # The groups that would change something on the seed.
  def groups
    GROUPS.keys.select do |group|
      GROUPS[group].any? { |field| facts.key?(field) && suggested.public_send(field) != seed.public_send(field) }
    end
  end

  # A seed with only the suggested facts, to show them from.
  def suggested
    @suggested ||= Seed.new(facts)
  end

  # Whether the seed has nothing there yet, so accepting it replaces nothing.
  def fills_a_gap?(group)
    GROUPS.fetch(group).all? { |field| self.class.unknown?(seed.public_send(field)) }
  end

  # Saves the chosen groups on the seed and dismisses the others. False, with the seed's errors, if it can't.
  def accept(chosen)
    fields = (groups & chosen).flat_map { |group| GROUPS[group] }
    seed.update(facts.slice(*fields).merge('suggestions' => seed.suggestions.to_h.merge('facts' => {})))
  end

  def dismiss
    accept([])
  end

  # Tells the owner there is something to look at. Nothing is said if it is all on the seed already.
  def notify
    SeedSuggestionsNotifier.with(record: seed).deliver(seed.owner) if any?
  end

  private

  def facts
    seed.suggestions&.dig('facts') || {}
  end
end
