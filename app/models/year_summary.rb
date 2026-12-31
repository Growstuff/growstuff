# frozen_string_literal: true

# A member's gardening over one period, such as a calendar year or the July to
# June growing year that ends at Matariki. Built once by YearSummaryBuilder so
# the story doesn't change under people as they add more records.
class YearSummary < ApplicationRecord
  # Which months each kind of edition covers, ending in the edition's year:
  # matariki-2027 runs from July 2026 to June 2027.
  EDITION_KINDS = {
    'calendar' => ->(year) { Date.new(year, 1, 1)..Date.new(year, 12, 31) },
    'matariki' => ->(year) { Date.new(year - 1, 7, 1)..Date.new(year, 6, 30) }
  }.freeze
  EDITION_FORMAT = /\A(#{EDITION_KINDS.keys.join('|')})-(\d{4})\z/

  belongs_to :member

  validates :edition, presence: true, uniqueness: { scope: :member_id }
  validates :period_start, :period_end, :generated_at, presence: true
  validate :period_end_after_start

  # The days an edition covers, as a range of dates, or nil when it isn't one we know.
  def self.period_for(edition)
    kind, year = EDITION_FORMAT.match(edition.to_s)&.captures
    EDITION_KINDS[kind]&.call(year.to_i)
  end

  def period
    period_start..period_end
  end

  private

  def period_end_after_start
    return if period_start.blank? || period_end.blank? || period_end > period_start

    errors.add(:period_end, :after_period_start)
  end
end
