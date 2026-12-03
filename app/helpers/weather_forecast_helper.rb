# frozen_string_literal: true

module WeatherForecastHelper
  ICONS = {
    heat: 'temperature-high', frost: 'snowflake', heavy_rain: 'cloud-showers-heavy', strong_wind: 'wind',
    freezing_rain: 'icicles', snow: 'snowflake', thunderstorm: 'cloud-bolt', hail: 'cloud-bolt'
  }.freeze

  def forecast_condition_icon(condition)
    icon('fas', ICONS.fetch(condition), 'aria-hidden': true)
  end

  def forecast_temperature(range)
    return t('weather_forecast.missing') unless range

    t('weather_forecast.temperature_range', low: range.first.round, high: range.last.round)
  end

  def forecast_rainfall(value)
    return t('weather_forecast.missing') if value.nil?

    t('weather_forecast.rainfall_amount', amount: number_with_precision(value, precision: 1, strip_insignificant_zeros: true))
  end

  def forecast_outlook(forecast)
    forecast.conditions.map { |condition| t("weather_forecast.conditions.#{condition}") }.to_sentence
  end

  def forecast_for_job_group(forecast, group)
    return unless forecast&.available? && %i(today week weekend next_weekend).include?(group.key)

    last_day = group.to || group.from
    days = forecast.days.select { |day| day[:date].between?(group.from, last_day) }
    # Do not present part of a weekend (or week) as the whole period's outlook.
    return unless days.pluck(:date).uniq.size == (last_day - group.from).to_i + 1

    WeatherForecast.new(forecast.place_name, days)
  end

  def forecast_header_condition(forecast)
    priority = %i(hail thunderstorm freezing_rain snow heat heavy_rain strong_wind frost)
    priority.find { |condition| forecast.hazards.include?(condition) }
  end

  def forecast_header_details(forecast)
    cautions = forecast.hazards.map { |hazard| t("weather_forecast.hazards.#{hazard}") }.to_sentence
    [t('weather_forecast.title', place: forecast.place_name), forecast_outlook(forecast), cautions,
     t('weather_forecast.caution')].compact_blank.join('. ')
  end
end
