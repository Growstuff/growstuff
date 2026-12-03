# frozen_string_literal: true

# Forecasts are deliberately separate from ERA5 history: never save predicted
# values as WeatherReadings, or use last year's weather as a live forecast.
class OpenMeteoForecastClient
  class Error < StandardError; end

  URL = 'https://api.open-meteo.com'
  VARIABLES = {
    'temperature_2m_min' => :temp_min_c,
    'temperature_2m_max' => :temp_max_c,
    'rain_sum'           => :rainfall_mm,
    'weather_code'       => :weather_code,
    'wind_gusts_10m_max' => :wind_gust_kmh,
    'snowfall_sum'       => :snowfall_cm
  }.freeze

  def initialize(connection: nil)
    @connection = connection || Faraday.new(url: URL, headers: { 'User-Agent' => OpenMeteoClient::USER_AGENT }) do |f|
      f.options.open_timeout = 2
      f.options.timeout = 3
    end
  end

  def daily(latitude:, longitude:)
    response = @connection.get('/v1/forecast', latitude:, longitude:, daily: VARIABLES.keys.join(','),
                                             forecast_days: 14, timezone: 'auto', temperature_unit: 'celsius',
                                             wind_speed_unit: 'kmh', precipitation_unit: 'mm')
    raise Error, "Open-Meteo answered #{response.status}" unless response.success?

    parse(JSON.parse(response.body))
  rescue Faraday::Error, JSON::ParserError, ArgumentError => e
    raise Error, e.message
  end

  private

  def parse(body)
    daily = body.is_a?(Hash) && body['daily']
    raise Error, 'Missing daily forecast' unless daily.is_a?(Hash) && daily['time'].is_a?(Array)
    raise Error, 'Invalid daily forecast' unless VARIABLES.keys.all? { |key| daily[key].nil? || daily[key].is_a?(Array) }

    daily['time'].first(14).each_with_index.map do |date, index|
      raise Error, 'Invalid forecast date' unless date.is_a?(String)

      values = VARIABLES.to_h do |key, name|
        value = daily.dig(key, index)
        [name, value.is_a?(Numeric) && value.finite? ? value : nil]
      end
      values.merge(date: Date.iso8601(date))
    end
  end
end
