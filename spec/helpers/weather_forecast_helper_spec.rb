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

  describe '#forecast_for_job_group' do
    subject(:summary) { helper.forecast_for_job_group(forecast, group) }

    let(:today) { Date.new(2026, 12, 3) }
    let(:days) do
      7.times.map do |offset|
        { date: today + offset, temp_min_c: offset, temp_max_c: offset + 10, rainfall_mm: offset, weather_code: 0 }
      end
    end
    let(:forecast) { WeatherForecast.new('Greenwich', days) }
    let(:group) { JobList::Group.new(key: :weekend, from: today + 2, to: today + 3) }

    it 'uses only the section’s forecast dates' do
      expect(summary.days.pluck(:date)).to eq [today + 2, today + 3]
    end

    it 'summarizes the section’s temperatures' do
      expect(summary.temperature_range).to eq [2, 13]
    end

    it 'sums only the section’s rainfall' do
      expect(summary.rainfall_mm).to eq 5
    end

    context 'with today’s section' do
      let(:group) { JobList::Group.new(key: :today, from: today) }

      it 'uses today alone' do
        expect(summary.days.pluck(:date)).to eq [today]
      end
    end

    context 'with a partially covered period' do
      let(:group) { JobList::Group.new(key: :next_weekend, from: today + 6, to: today + 7) }

      it 'does not label a partial forecast as the whole weekend' do
        expect(summary).to be_nil
      end
    end

    context 'without a forecast' do
      let(:forecast) { nil }

      it 'leaves out the summary' do
        expect(summary).to be_nil
      end
    end

    %i(overdue later someday done).each do |key|
      context "with the #{key} section" do
        let(:group) { JobList::Group.new(key:, from: today, to: today + 1) }

        it 'does not attach a forecast to an undated or past section' do
          expect(summary).to be_nil
        end
      end
    end
  end

  describe '#forecast_header_condition' do
    it 'does not label routine conditions or fog' do
      forecast = WeatherForecast.new('Adelaide', [{ weather_code: 3 }, { weather_code: 45 }])
      expect(helper.forecast_header_condition(forecast)).to be_nil
    end

    it 'indicates high temperatures without claiming an official heat wave' do
      forecast = WeatherForecast.new('Adelaide', [{ weather_code: 0, temp_max_c: 40 }])
      expect(helper.forecast_header_condition(forecast)).to eq :heat
    end

    it 'prioritizes storms over clear skies' do
      forecast = WeatherForecast.new('Greenwich', [{ weather_code: 0 }, { weather_code: 95 }])
      expect(helper.forecast_header_condition(forecast)).to eq :thunderstorm
    end
  end
end
