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
  # The notification that it is ready.
  has_many :noticed_events, as: :record, class_name: 'Noticed::Event', dependent: :destroy

  validates :edition, presence: true, uniqueness: { scope: :member_id }
  validates :period_start, :period_end, :generated_at, presence: true
  validate :period_end_after_start

  # The days an edition covers, as a range of dates, or nil when it isn't one we know.
  def self.period_for(edition)
    kind, year = EDITION_FORMAT.match(edition.to_s)&.captures
    EDITION_KINDS[kind]&.call(year.to_i)
  end

  # The edition as its address says it: 2026 for calendar-2026, as most are calendar years.
  def self.edition_from_param(param)
    param.to_s.match?(/\A\d{4}\z/) ? "calendar-#{param}" : param.to_s
  end

  # The newest summary a member has been told about and hasn't seen or dismissed, to show them once.
  def self.waiting_for(member)
    member.year_summaries.where.not(notified_at: nil).order(period_end: :desc).first.then do |summary|
      summary unless summary.nil? || summary.dismissed?
    end
  end

  def period
    period_start..period_end
  end

  # What goes in its address: 2026, or matariki-2027.
  def edition_param
    edition.delete_prefix('calendar-')
  end

  # The year it is of, as people say it: 2026, or Matariki 2027.
  def subject
    kind, year = EDITION_FORMAT.match(edition)&.captures
    kind == 'calendar' ? year : I18n.t("year_summaries.editions.#{kind}", year:, default: edition)
  end

  # Seen or put aside by its member, so it no longer waits for them. Kept in their settings.
  def dismissed?
    member.settings.fetch('year_summaries_dismissed', []).include?(edition)
  end

  def dismiss!
    dismissed = (member.settings.fetch('year_summaries_dismissed', []) + [edition]).uniq
    settings = member.settings.merge('year_summaries_dismissed' => dismissed)
    member.update_column(:settings, settings) # rubocop:disable Rails/SkipsModelValidations
  end

  private

  def period_end_after_start
    return if period_start.blank? || period_end.blank? || period_end > period_start

    errors.add(:period_end, :after_period_start)
  end
end
