# frozen_string_literal: true

require 'rails_helper'

describe WeatherForecastHelper do
  describe '#forecast_temperature' do
    it 'formats the temperature range' do
      expect(helper.forecast_temperature([-1.2, 18.4])).to eq I18n.t('weather_forecast.temperature_range', low: -1, high: 18)
    end

    it 'identifies missing temperatures' do
      expect(helper.forecast_temperature(nil)).to eq I18n.t('weather_forecast.missing')
    end
  end

  describe '#forecast_rainfall' do
    it 'keeps zero rainfall as a measurement' do
      expect(helper.forecast_rainfall(0)).to eq I18n.t('weather_forecast.rainfall_amount', amount: '0')
    end

    it 'identifies missing rain data' do
      expect(helper.forecast_rainfall(nil)).to eq I18n.t('weather_forecast.missing')
    end
  end

  describe '#forecast_outlook' do
    it 'translates the forecast conditions' do
      forecast = WeatherForecast.new('Greenwich', [{ weather_code: 95 }])
      expect(helper.forecast_outlook(forecast)).to eq I18n.t('weather_forecast.conditions.thunderstorm')
    end
  end
end
