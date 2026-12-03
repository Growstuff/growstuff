# frozen_string_literal: true

require 'rails_helper'

describe WeatherForecast do
  let(:day) do
    { date: Date.new(2026, 12, 3), temp_min_c: 4, temp_max_c: 18, rainfall_mm: 2, weather_code: 0, wind_gust_kmh: 10 }
  end

  describe '.for' do
    subject(:forecast) { described_class.for(member, client:, cache:) }

    let(:member) { build(:london_member) }
    let(:client) { instance_double(OpenMeteoForecastClient, daily: [day]) }
    let(:cache) { ActiveSupport::Cache::MemoryStore.new }

    it 'fetches the member’s weather cell' do
      expect(client).to receive(:daily).with(latitude: 51.5, longitude: 0.0)
      forecast
    end

    it 'shares cached forecasts between requests' do
      expect(client).to receive(:daily).once
      forecast
      described_class.for(member, client:, cache:)
    end

    it 'refreshes after an hour' do
      expect(client).to receive(:daily).twice
      forecast
      Timecop.travel(61.minutes.from_now) { described_class.for(member, client:, cache:) }
    end

    it 'shares cached forecasts between members in the same cell' do
      expect(client).to receive(:daily).once
      forecast
      neighbour = build(:member, location: 'Nearby, UK', latitude: 51.49, longitude: 0.01)
      described_class.for(neighbour, client:, cache:)
    end

    context 'without a location' do
      let(:member) { build(:member) }

      it 'does not fetch a forecast' do
        expect(client).not_to receive(:daily)
        forecast
      end

      it 'has no outlook' do
        expect(forecast).to be_nil
      end
    end

    context 'without a signed-in member' do
      let(:member) { nil }

      it 'has no outlook' do
        expect(forecast).to be_nil
      end
    end

    context 'when the API fails' do
      before { allow(client).to receive(:daily).and_raise(OpenMeteoForecastClient::Error, 'unavailable') }

      it 'returns an unavailable outlook' do
        expect(forecast).not_to be_available
      end

      it 'does not retry on every page view' do
        expect(client).to receive(:daily).once
        forecast
        described_class.for(member, client:, cache:)
      end

      it 'retries after five minutes' do
        expect(client).to receive(:daily).twice
        forecast
        Timecop.travel(6.minutes.from_now) { described_class.for(member, client:, cache:) }
      end
    end
  end

  describe '#hazards' do
    subject(:hazards) { described_class.new('Greenwich', [day.merge(values)]).hazards }

    {
      frost: { temp_min_c: 0 }, heat: { temp_max_c: 32 }, heavy_rain: { rainfall_mm: 20 },
      strong_wind: { wind_gust_kmh: 50 }, thunderstorm: { weather_code: 95 }, hail: { weather_code: 99 },
      freezing_rain: { weather_code: 66 }, snow: { snowfall_cm: 1 }, fog: { weather_code: 45 }
    }.each do |hazard, measurements|
      context "with #{hazard}" do
        let(:values) { measurements }

        it 'includes the caution' do
          expect(hazards).to include hazard
        end
      end
    end

    context 'with several adverse conditions' do
      let(:values) { { temp_min_c: -2, temp_max_c: 33, rainfall_mm: 25, wind_gust_kmh: 65, weather_code: 95 } }

      it 'keeps all cautions' do
        expect(hazards).to contain_exactly(:frost, :heat, :heavy_rain, :strong_wind, :thunderstorm)
      end
    end

    context 'with mild weather' do
      let(:values) { {} }

      it 'has no cautions' do
        expect(hazards).to be_empty
      end
    end
  end

  describe '#rainfall_mm' do
    it 'totals the forecast rainfall' do
      expect(described_class.new('Greenwich', [day, day]).rainfall_mm).to eq 4
    end

    it 'does not report a misleading total with missing rain data' do
      forecast = described_class.new('Greenwich', [day, day.merge(rainfall_mm: nil)])
      expect(forecast.rainfall_mm).to be_nil
    end
  end

  describe '#temperature_range' do
    it 'summarizes the coldest low and warmest high' do
      forecast = described_class.new('Greenwich', [day, day.merge(temp_min_c: -2, temp_max_c: 20)])
      expect(forecast.temperature_range).to eq [-2, 20]
    end

    it 'does not invent missing temperatures' do
      forecast = described_class.new('Greenwich', [day.merge(temp_min_c: nil)])
      expect(forecast.temperature_range).to be_nil
    end
  end

  describe '#condition' do
    it 'handles missing weather codes' do
      expect(described_class.new('Greenwich', []).condition({})).to eq :unknown
    end
  end
end
