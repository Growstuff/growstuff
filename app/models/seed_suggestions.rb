# frozen_string_literal: true

# What a program read on the photos of a seed's packet, waiting for the seed's owner to accept or dismiss it.
# Kept in the seed's `suggestions` as { facts: { field => value }, facts_complete: whether the program looked for them
# all, on both sides, so that a fact not there is not on the packet and it need not be read again, comment: anything
# the owner should know about them, such as a safety warning or the packet contradicting itself, location: where the
# months to sow were worked out for, if the packet has them differ by place, jobs: what the packet says to do after
# sowing, for when the owner sows it (see PacketJob), by: the program, at: when, answered_at: when the owner last
# saved or dismissed them }. The facts stay once answered, so the owner can change their mind.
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
    'hardiness'    => %w(hardiness),
    'notes'        => %w(description)
  }.freeze
  FIELDS = GROUPS.values.flatten.freeze
  COMMENT_LENGTH = 300
  NOTES_LENGTH = 1500

  class << self
    # Suggestions as they may be kept: only the fields above, and only values the seed can have.
    def clean(given, seed)
      given = given.to_h.deep_stringify_keys
      facts = given['facts'].is_a?(Hash) ? given['facts'].slice(*FIELDS) : {}
      facts['description'] = facts['description'].to_s.strip.truncate(NOTES_LENGTH, separator: ' ')
      { 'facts'          => facts.select { |field, value| possible?(seed, field, value) },
        'facts_complete' => given['facts_complete'] == true,
        'comment'        => given['comment'].to_s.squish.truncate(COMMENT_LENGTH, separator: ' '),
        'location'       => given['location'].to_s.squish.first(100),
        'jobs'           => PacketJob.clean(given['jobs']),
        'by'             => given['by'].to_s.first(100),
        'at'             => Time.current.iso8601 }
    end

    # A member's seeds with something for them to answer.
    def waiting_for(member)
      member.seeds.with_suggestions.includes(:crop).order(:id).map { |seed| new(seed) }.select(&:waiting?)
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
    kept['by'].presence
  end

  def comment
    kept['comment'].presence
  end

  # Where a group was worked out for, by its first name: "Wellington" of "Wellington, New Zealand". Only the months to
  # sow depend on it, and only on some packets.
  def location_for(group)
    kept['location'].to_s.split(',').first.presence if group == 'sow_months'
  end

  # What the packet says to do after sowing. Kept whatever the owner says to the facts, as they are asked about these
  # when they sow the seed.
  def jobs
    Array(kept['jobs']).map { |job| PacketJob.new(job) }
  end

  # The groups that would change something on the seed.
  def groups
    GROUPS.keys.select do |group|
      GROUPS[group].any? { |field| facts.key?(field) && changes?(field) }
    end
  end

  # A seed with only the suggested facts, to show them from.
  def suggested
    @suggested ||= Seed.new(facts)
  end

  # Whether it goes after what the seed has there, instead of replacing it: the notes are the owner's own words.
  def adds_to?(group)
    group == 'notes' && seed.description.present?
  end

  # Whether accepting it would lose something the seed has there.
  def replaces?(group)
    !adds_to?(group) && GROUPS.fetch(group).any? { |field| !self.class.unknown?(seed.public_send(field)) }
  end

  # Whether the owner has yet to save or dismiss them.
  def waiting?
    any? && kept['answered_at'].nil?
  end

  # Whether there are some the owner dismissed, that they could have back.
  def dismissed?
    any? && !waiting?
  end

  # Saves the chosen groups on the seed and dismisses the others. False, with the seed's errors, if it can't.
  # A group is saved whole, as it was shown: "7 days" replaces all of "10-14 days", and not only its start.
  def accept(chosen)
    accepted = GROUPS.values_at(*(groups & chosen)).flatten.index_with { |field| facts[field] }
    accepted['description'] &&= [seed.description.presence, accepted['description']].compact.join("\n\n")
    seed.update(accepted.merge('suggestions' => kept.merge('answered_at' => Time.current.iso8601)))
  end

  def dismiss
    accept([])
  end

  # Has the owner asked again about those they dismissed.
  def bring_back
    seed.update(suggestions: kept.except('answered_at'))
  end

  # Tells the owner there is something to look at. Nothing is said if it is all on the seed already, or if they
  # have yet to read the last time they were told.
  def notify
    return if !waiting? || SeedSuggestionsNotifier.unread_by?(seed.owner)

    SeedSuggestionsNotifier.with(record: seed.owner).deliver(seed.owner)
  end

  private

  def changes?(field)
    return seed.description.to_s.exclude?(facts[field]) if field == 'description'

    suggested.public_send(field) != seed.public_send(field)
  end

  def kept
    seed.suggestions || {}
  end

  def facts
    kept['facts'] || {}
  end
end
