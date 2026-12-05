# frozen_string_literal: true

module WeatherForecastHelper
  ICONS = {
    clear: 'sun', partly_cloudy: 'cloud-sun', overcast: 'cloud', fog: 'smog',
    drizzle: 'cloud-rain', rain: 'cloud-rain', showers: 'cloud-showers-heavy',
    freezing_rain: 'icicles', snow: 'snowflake', thunderstorm: 'cloud-bolt', hail: 'cloud-bolt', unknown: 'cloud'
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
end
