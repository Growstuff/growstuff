# frozen_string_literal: true

require 'rails_helper'

describe OpenMeteoForecastClient do
  subject(:days) { client.daily(latitude: 51.5, longitude: 0.0) }

  let(:client) { described_class.new(connection:) }
  let(:stubs) { Faraday::Adapter::Test::Stubs.new }
  let(:connection) { Faraday.new(url: 'https://api.test') { |f| f.adapter :test, stubs } }
  let(:params) { {} }
  let(:body) do
    { daily: { time: %w(2026-12-03 2026-12-04), temperature_2m_min: [-1, nil], temperature_2m_max: [8, 9],
               rain_sum: [12.5, nil], weather_code: [95, 3], wind_gusts_10m_max: [60, 15], snowfall_sum: [0, 0] } }
  end

  around { |example| VCR.turned_off(&example) }

  before do
    stubs.get('/v1/forecast') do |env|
      params.merge!(env.params)
      [200, {}, body.to_json]
    end
  end

  it 'requests enough days to cover next weekend in the location’s timezone' do
    days
    expect(params.slice('forecast_days', 'timezone')).to eq('forecast_days' => '14', 'timezone' => 'auto')
  end

  it 'requests metric units explicitly' do
    days
    expect(params.slice('temperature_unit', 'wind_speed_unit', 'precipitation_unit'))
      .to eq('temperature_unit' => 'celsius', 'wind_speed_unit' => 'kmh', 'precipitation_unit' => 'mm')
  end

  it 'maps the forecast by the provider’s local dates' do
    expect(days.first).to eq(date: Date.new(2026, 12, 3), temp_min_c: -1, temp_max_c: 8, rainfall_mm: 12.5,
                             weather_code: 95, wind_gust_kmh: 60, snowfall_cm: 0)
  end

  it 'preserves missing measurements rather than making them zero' do
    expect(days.last[:rainfall_mm]).to be_nil
  end

  context 'with a malformed response' do
    let(:body) { { daily: { time: ['not-a-date'] } } }

    it 'raises a forecast error' do
      expect { days }.to raise_error(described_class::Error)
    end
  end

  context 'without daily data' do
    let(:body) { { error: true } }

    it 'raises a forecast error' do
      expect { days }.to raise_error(described_class::Error)
    end
  end

  context 'with an invalid measurement array' do
    let(:body) { { daily: { time: ['2026-12-03'], rain_sum: 12 } } }

    it 'raises a forecast error' do
      expect { days }.to raise_error(described_class::Error)
    end
  end

  context 'when the API fails' do
    before do
      stubs.clear
      stubs.get('/v1/forecast') { [429, {}, '{}'] }
    end

    it 'raises a forecast error' do
      expect { days }.to raise_error(described_class::Error, /429/)
    end
  end

  context 'when the request times out' do
    before do
      stubs.clear
      stubs.get('/v1/forecast') { raise Faraday::TimeoutError }
    end

    it 'raises a forecast error' do
      expect { days }.to raise_error(described_class::Error)
    end
  end
end
