# frozen_string_literal: true

# The year that the charts of a year show: four whole seasons, which are the last two, this one and the one to come. Today is
# always in the third, so there is more recorded to look back on than there is of the usual to look ahead to.
# It moves along when a season ends, not at new year.
class FourSeasons
  include SeasonsHelper

  # name: :spring, :summer, :autumn or :winter, or nil when we don't know which hemisphere it is for. months: the first day of
  # each of its three months.
  Season = Data.define(:name, :months) do
    # "2026", or "2026–27" for a season that runs over new year.
    def years
      first, last = months.minmax
      first.year == last.year ? first.year.to_s : "#{first.year}–#{last.strftime('%y')}"
    end
  end

  def initialize(today:, latitude: nil)
    @today = today
    @half = hemisphere(latitude)
  end

  # The first day of each of the twelve months.
  def months
    @months ||= (0...12).map { |count| first_month >> count }
  end

  def seasons
    @seasons ||= months.each_slice(3).map { |months| Season.new(name: (season_in(@half, months.first) if @half), months:) }
  end

  # Whether the month is the one we are in.
  def now?(month)
    month == @today.beginning_of_month
  end

  private

  # Seasons start in March, June, September and December in both hemispheres.
  def first_month
    this_month = @today.beginning_of_month
    this_month << ((this_month.month % 3) + 6)
  end
end
