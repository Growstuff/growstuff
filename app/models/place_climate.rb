# frozen_string_literal: true

# What a place's weather is usually like, month by month, and how the last twelve months compare, from the ClimateMonth rows
# of its weather cell. It holds the working out for the rainfall and temperature sections of a place's page, and no text.
# "Usual" is the average of the complete calendar years we hold, about thirty. Approximate and regional.
class PlaceClimate
  # The column each measure is kept in.
  COLUMNS = { rain: :rain_mm, air: :temp_mean_c, soil: :soil_temp_c }.freeze
  # How far the latest rain, as a share of the usual, can be from the usual and still be close to it.
  RAIN_CLOSE = 0.15
  # How far the latest air temperature, in degrees, can be from the usual to be close to it, and to be a little different.
  AIR_CLOSE = 0.3
  AIR_A_LITTLE = 1.0

  # The hottest, coldest and so on, with the day: { value:, on: }.
  Record = Struct.new(:value, :on)

  # The most extreme day of the years we hold, and of the last twelve months, as the column of the figure, the column of its date
  # and how to pick the best: Record for :hottest_day, :coldest_night, :warmest_soil or :coldest_soil.
  RECORDS = { hottest_day: %i(temp_max_c temp_max_on max_by), coldest_night: %i(temp_min_c temp_min_on min_by),
              warmest_soil: %i(soil_temp_max_c soil_temp_max_on max_by), coldest_soil: %i(soil_temp_min_c soil_temp_min_on min_by) }.freeze

  # A single month on record: the month number, its year and the figure.
  MonthRecord = Struct.new(:month, :year, :value)

  attr_reader :today

  # place: anything with a weather_cell, such as a Garden or a Place. Nil when we have no months for its cell.
  def self.for(place, today: Time.zone.today)
    return unless place.weather_located?

    months = ClimateMonth.at(*place.weather_cell).to_a
    new(months, today:, recent: ClimateRecent.at(*place.weather_cell).first) if months.any?
  end

  # recent: the ClimateRecent of the cell, if we hold one.
  def initialize(months, today:, recent: nil)
    @today = today
    @recent = recent
    @months = months
    @past = months.reject { |month| month.year >= today.year }.group_by(&:month)
    # The month we are in and the eleven before it.
    @latest = months.select { |month| first_day(month).between?(today.beginning_of_month << 11, today) }
      .sort_by { |month| first_day(month) }
  end

  # How many complete years the usual figures are from.
  def years_held
    @past.values.flatten.map(&:year).uniq.size
  end

  # The seasons the charts show.
  def four_seasons
    @four_seasons ||= FourSeasons.new(today:, latitude: @months.first&.latitude)
  end

  # The first day the latest weather is from, or nil with none of the last twelve months.
  def latest_from
    first_day(@latest.first) if @latest.any?
  end

  # { month number => the usual figure for the month } for :rain, :air or :soil, leaving out months with none.
  def usual(measure)
    @usual ||= {}
    @usual[measure] ||= @past.transform_values { |rows| average(rows.filter_map(&COLUMNS.fetch(measure))) }.compact
  end

  # { first day of the month => its figure } for :rain, :air or :soil, for the last twelve months, oldest first, leaving out
  # months with none. The current month is the part gone so far.
  def latest(measure)
    @latest.to_h { |row| [first_day(row), row[COLUMNS.fetch(measure)]] }.compact
  end

  def usual_rain_for_year
    usual(:rain).values.sum
  end

  # The rain of the last twelve months, and the rain that usually falls in them, over the months we have both for. The month
  # the data stops in counts for the part of it gone, in both.
  def latest_rain
    paired(:rain).sum(&:rain_mm)
  end

  def usual_rain
    paired(:rain).sum { |row| usual(:rain)[row.month] * share_of_month(row) }
  end

  # The rain of the last twelve months as a share of the usual, as a fraction, or nil with no figures.
  def rain_share
    usual_rain.positive? ? latest_rain / usual_rain : nil
  end

  # :drier, :close or :wetter than usual, or nil.
  def rain_comparison
    return unless rain_share

    if rain_share < 1 - RAIN_CLOSE then :drier
    elsif rain_share > 1 + RAIN_CLOSE then :wetter
    else :close
    end
  end

  # The average air temperature of the last twelve months, and what it usually is, each weighted by the days counted.
  def latest_air
    weighted_air(&:temp_mean_c)
  end

  def usual_air
    weighted_air { |row| usual(:air)[row.month] }
  end

  def air_difference
    (latest_air - usual_air).round(1) if latest_air && usual_air
  end

  # :cooler, :a_little_cooler, :close, :a_little_warmer or :warmer than usual, or nil.
  def air_comparison
    compare_air(air_difference)
  end

  # The latest 30 days' average air temperature, and the dates they cover, or nil when we have none.
  def air_recent
    @recent&.temp_mean_c
  end

  def recent_dates
    @recent.starts_on..@recent.ends_on if @recent
  end

  # What the average air temperature usually is over those dates: each day takes the usual for its month.
  def air_recent_usual
    return unless recent_dates

    usuals = recent_dates.filter_map { |date| usual(:air)[date.month] }
    (usuals.sum / usuals.size).round(1) if usuals.any?
  end

  def air_recent_difference
    (air_recent - air_recent_usual).round(1) if air_recent && air_recent_usual
  end

  # :cooler, :a_little_cooler, :close, :a_little_warmer or :warmer than usual for the latest 30 days, or nil.
  def air_recent_comparison
    compare_air(air_recent_difference)
  end

  # The month number with the most or least of a measure, usually, and the figure: [month, value].
  def extreme_month(measure, direction)
    usual(measure).public_send(direction == :most ? :max_by : :min_by) { |_, value| value }
  end

  # The wettest, driest, warmest or coldest single whole month we hold, as MonthRecord, for :rain, :air or :soil and
  # :most or :least. The first of equal months wins.
  def record_month(measure, direction)
    column = COLUMNS.fetch(measure)
    rows = @months.select { |row| share_of_month(row) >= 1 && row[column] }
    row = rows.sort_by { |r| [r.year, r.month] }.public_send(direction == :most ? :max_by : :min_by) { |r| r[column] }
    MonthRecord.new(row.month, row.year, row[column]) if row
  end

  def record(name)
    best(@months, name)
  end

  # The same for the last twelve months.
  def latest_record(name)
    best(@latest, name)
  end

  private

  # The first day of the month a row is for.
  def first_day(row)
    Date.new(row.year, row.month)
  end

  # How far a difference in air temperature is from usual, as the symbol air_comparison gives, or nil with none.
  def compare_air(difference)
    return unless difference

    direction = difference.negative? ? 'cooler' : 'warmer'
    if difference.abs < AIR_CLOSE then :close
    elsif difference.abs < AIR_A_LITTLE then :"a_little_#{direction}"
    else direction.to_sym
    end
  end

  def average(values)
    (values.sum / values.size).round(1) if values.any?
  end

  # How much of its month a row's days are: 1 for a whole month.
  def share_of_month(row)
    row.days.fdiv(Time.days_in_month(row.month, row.year))
  end

  # The latest months that have a figure for the measure and a usual one to set it against.
  def paired(measure)
    @latest.select { |row| row[COLUMNS.fetch(measure)] && usual(measure)[row.month] }
  end

  def weighted_air
    rows = paired(:air)
    days = rows.sum(&:days)
    (rows.sum { |row| yield(row) * row.days } / days).round(1) if days.positive?
  end

  # The most extreme day in the rows, by one of RECORDS.
  def best(rows, name)
    value, date, pick = RECORDS.fetch(name)
    row = rows.select(&value).public_send(pick, &value)
    Record.new(row[value], row[date]) if row
  end
end
