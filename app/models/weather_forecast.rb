# frozen_string_literal: true

# An outlook for the signed-in member's place, shared by the jobs and
# home pages. Cache by coarse weather cell, not by member or precise address.
class WeatherForecast
  CACHE_VERSION = 2
  attr_reader :place_name, :days

  def self.for(member, client: OpenMeteoForecastClient.new, cache: Rails.cache)
    return unless member&.located? && Feature.enabled?(:planting_weather, member)

    latitude, longitude = WeatherReading.grid_point(member.latitude, member.longitude)
    key = ['weather-forecast', CACHE_VERSION, latitude, longitude]
    days = cache.fetch(key, expires_in: 1.hour, race_condition_ttl: 15.seconds) { client.daily(latitude:, longitude:) }
    new(member.location_place, days)
  rescue OpenMeteoForecastClient::Error => e
    Rails.logger.warn("WeatherForecast: #{e.message}")
    cache.write(key, [], expires_in: 5.minutes)
    new(member.location_place, [])
  end

  def initialize(place_name, days)
    @place_name = place_name
    @days = days
  end

  # Notepad edits only need the outlook already fetched for the page. Never
  # make adding or crossing off a job wait for a fresh external request.
  def self.cached_for(member, cache: Rails.cache)
    return unless member&.located? && Feature.enabled?(:planting_weather, member)

    latitude, longitude = WeatherReading.grid_point(member.latitude, member.longitude)
    days = cache.read(['weather-forecast', CACHE_VERSION, latitude, longitude])
    new(member.location_place, days) if days
  end

  def available?
    days.any?
  end

  def temperature_range
    lows = days.filter_map { |day| day[:temp_min_c] }
    highs = days.filter_map { |day| day[:temp_max_c] }
    [lows.min, highs.max] if lows.any? && highs.any?
  end

  def rainfall_mm
    values = days.pluck(:rainfall_mm)
    values.sum if values.any? && values.none?(nil)
  end

  def conditions
    days.filter_map { |day| condition(day) }.uniq
  end

  # Only model significant weather events. Routine conditions, fog and missing
  # codes deliberately have no label rather than dominating a whole section.
  def condition(day)
    case day[:weather_code]
    when 56, 57, 66, 67 then :freezing_rain
    when 71, 73, 75, 77, 85, 86 then :snow
    when 95, 97 then :thunderstorm
    when 96, 99 then :hail
    end
  end

  # General gardening cautions, not official weather warnings. Keep these as
  # individual conditions: a storm must not hide frost, heat or strong wind.
  def hazards
    risks = []
    risks << :frost if days.any? { |day| day[:temp_min_c] && day[:temp_min_c] <= 0 }
    risks << :heat if days.any? { |day| day[:temp_max_c] && day[:temp_max_c] >= 32 }
    risks << :heavy_rain if days.any? { |day| day[:rainfall_mm] && day[:rainfall_mm] >= 20 }
    risks << :strong_wind if days.any? { |day| day[:wind_gust_kmh] && day[:wind_gust_kmh] >= 50 }
    risks.concat(conditions)
    risks << :snow if days.any? { |day| day[:snowfall_cm]&.positive? }
    risks.uniq
  end
end
