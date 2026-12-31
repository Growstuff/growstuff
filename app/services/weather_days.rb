# frozen_string_literal: true

# The highs and lows that a list of plantings has grown through, and those of the year before each was planted, for working
# out the heat they have had. It asks the database once for all of them, the first time any of them needs its weather, so a
# page of plantings doesn't ask for each one's.
class WeatherDays
  # What GrowingDegreeDays reads of a day.
  Day = Struct.new(:date, :temp_max_c, :temp_min_c)

  def initialize(plantings)
    @plantings = plantings
  end

  # The days we hold for the weather cell, oldest first.
  def between(cell, from, to)
    days.fetch(cell, []).select { |day| day.date.between?(from, to) }
  end

  private

  def days
    @days ||= rows.group_by { |latitude, longitude, *| [latitude, longitude] }
      .transform_values { |found| found.map { |_, _, *day| Day.new(*day) } }
  end

  def rows
    ranges = first_days.map { |cell, first_day| WeatherReading.at(*cell).between(first_day, Time.zone.today) }
    return [] if ranges.empty?

    ranges.reduce(:or).order(:date).pluck(:latitude, :longitude, :date, :temp_max_c, :temp_min_c)
  end

  # { weather cell => the first day any of its plantings needs }
  def first_days
    located = @plantings.select { |planting| planting.planted_at.present? && planting.weather_located? }
    located.group_by(&:weather_cell).transform_values { |plantings| plantings.map(&:planted_at).min.prev_year }
  end
end
