# frozen_string_literal: true

# A job that a seed's packet says to do after sowing, such as thinning the seedlings. Kept in the seed's suggestions
# (see SeedSuggestions#jobs), and offered for each planting of the seed (see PacketJobs).
class PacketJob
  # The types of job, and how a crop's job template words the same one.
  STEPS = {
    'thin'       => /\bthin\b.*\bseedlings?\b/i,
    'prick_out'  => /\bprick/i,
    'harden_off' => /\bharden/i,
    'transplant' => /\b(transplant|plant out)\b/i,
    'support'    => /\b(stakes?|cages?|supports?|trellis)\b/i,
    'feed'       => /\b(feed|fertili[sz]e)\b/i,
    'pinch_out'  => /\bpinch (out|back)\b/i,
    'earth_up'   => /\b(earth|hill|mound) (up|soil)\b/i,
    'mulch'      => /\bmulch\b/i,
    'protect'    => /\b(protect|against)\b/i,
    'sow_again'  => /\bsow (another|again|more)\b/i
  }.freeze
  NAME_LENGTH = 100
  WORDS_LENGTH = 250
  DAYS = (1..730)
  MOST = 10

  class << self
    # Jobs as they may be kept, from what a program read. One of each name, as that is what the grower chooses by.
    def clean(given)
      jobs = Array.wrap(given).grep(Hash).map { |job| clean_one(job) }
      jobs.reject { |job| job['name'].blank? }.uniq { |job| job['name'].downcase }.first(MOST)
    end

    private

    def clean_one(job)
      days = job['days_after_sowing']
      { 'type'              => (job['type'] if STEPS.key?(job['type'])),
        'name'              => job['name'].to_s.squish.truncate(NAME_LENGTH, separator: ' '),
        'words'             => job['words'].to_s.squish.truncate(WORDS_LENGTH, separator: ' '),
        'days_after_sowing' => (days if days.is_a?(Integer) && DAYS.cover?(days)) }
    end
  end

  attr_reader :type, :name, :words, :days_after_sowing

  def initialize(kept)
    @type, @name, @words, @days_after_sowing = kept.values_at('type', 'name', 'words', 'days_after_sowing')
  end

  # Whether a step of a crop's job template is this job.
  def same_as?(step)
    STEPS.key?(type) && step.name.match?(STEPS[type])
  end
end
