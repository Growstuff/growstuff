# frozen_string_literal: true

# Works out the dates a planting is expected to have its first harvest, its last harvest and to finish, and keeps them on
# the planting so pages read them instead of working them out again from the weather. The first harvest comes from the
# heat the garden's weather gives the crop, else the crop's median days. The finish is the crop's usual finish, but never
# before the harvests. Refreshed by RefreshPlantingPredictionsJob when the planting changes.
class PlantingPredictions
  DATES = %i(first_harvest_predicted_at last_harvest_predicted_at finish_predicted_at).freeze

  def self.refresh(planting)
    new(planting).refresh
  end

  def initialize(planting, today: Time.zone.today)
    @planting = planting
    @today = today
  end

  # Saves the dates without touching updated_at, which would expire the planting's cached cards.
  def refresh
    @planting.update_columns(dates) # rubocop:disable Rails/SkipsModelValidations
  end

  def dates
    return DATES.index_with(nil) if @planting.planted_at.blank?

    { first_harvest_predicted_at: first_harvest_at, last_harvest_predicted_at: last_harvest_at, finish_predicted_at: finish_at }
  end

  private

  def crop
    @planting.crop
  end

  def planted_at
    @planting.planted_at
  end

  def first_harvest_at
    @first_harvest_at ||= heat_first_harvest_at || days_first_harvest_at
  end

  def last_harvest_at
    planted_at + crop.median_days_to_last_harvest.days if crop.median_days_to_last_harvest.present?
  end

  def days_first_harvest_at
    planted_at + crop.median_days_to_first_harvest.days if crop.median_days_to_first_harvest.present?
  end

  # The day the crop's usual lifespan ends, or later if the harvests we predict run past it. Nil for a failed planting
  # or a crop with no usual lifespan.
  def finish_at
    median = @planting.median_lifespan_days
    return if @planting.failed? || median.blank?

    [planted_at + median.days, harvests_finish_at].compact.max
  end

  # Only for an annual, which is grown to a finish.
  def harvests_finish_at
    [heat_first_harvest_at, last_harvest_at].compact.max if crop.annual?
  end

  # When the heat this crop needs for a first harvest has been felt in the garden's weather so far and as expected, or nil
  # when we don't know the heat it needs or have no weather for the garden.
  def heat_first_harvest_at
    return @heat_first_harvest_at if defined?(@heat_first_harvest_at)

    @heat_first_harvest_at = heat_date
  end

  def heat_date
    heat = crop.ecocrop_heat_data
    return unless heat && @planting.weather_located?

    degree_days = GrowingDegreeDays.new(base: heat.tmin)
    observed = @planting.weather_cell_readings.select(*WeatherReading::CHARTED).between(planted_at, @today).order(:date).to_a
    # Without a reading yet, ask from the day before planting: the default would ask when the planting is due, which
    # depends on the dates worked out here.
    to_come = @planting.projected_weather_readings(after: observed.last&.date || (planted_at - 1), through: planted_at + heat.gmax)
    degree_days.date_reaching(heat.first_harvest_degree_days, observed) ||
      degree_days.date_reaching(heat.first_harvest_degree_days, observed + to_come)
  end
end
