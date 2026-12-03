# frozen_string_literal: true

require 'rails_helper'

describe JobsController, '#index forecast' do
  let(:member) { create(:london_member) }
  let(:days) { [{ date: Date.new(2026, 12, 3), temp_min_c: -1, temp_max_c: 8, rainfall_mm: 22, weather_code: 95 }] }
  let(:forecast) { WeatherForecast.new('Greenwich', days) }

  before do
    allow(WeatherForecast).to receive(:for).and_return(forecast)
    sign_in member
  end

  it 'places the forecast beside the member’s jobs' do
    get member_jobs_path(member)
    expect(response.parsed_body.at_css('aside.jobs-forecast .weather-forecast')).to be_present
  end

  it 'shows the forecast’s daily conditions' do
    get member_jobs_path(member)
    expect(response.parsed_body.css('.weather-forecast-day').size).to eq 1
  end

  it 'shows adverse weather' do
    get member_jobs_path(member)
    expect(response.parsed_body.css('.weather-forecast-hazards li').size).to eq 3
  end

  it 'uses the signed-in member’s location on another member’s list' do
    expect(WeatherForecast).to receive(:for).with(member)
    get member_jobs_path(create(:member))
  end

  it 'does not fetch forecasts for data exports' do
    expect(WeatherForecast).not_to receive(:for)
    get member_jobs_path(member, format: :json)
  end

  it 'does not fetch forecasts when updating notepad groups' do
    expect(WeatherForecast).not_to receive(:for)
    get member_jobs_path(member), xhr: true
  end

  context 'when signed out' do
    before { sign_out member }

    it 'does not fetch a forecast' do
      expect(WeatherForecast).not_to receive(:for)
      get jobs_path
    end
  end

  context 'without a saved location' do
    before { allow(WeatherForecast).to receive(:for).and_return(nil) }

    it 'keeps the full-width notepad' do
      get member_jobs_path(member)
      expect(response.parsed_body.at_css('.col-12 > .notepad')).to be_present
    end
  end

  context 'when the forecast is unavailable' do
    let(:days) { [] }

    it 'still renders the jobs' do
      get member_jobs_path(member)
      expect(response.parsed_body.at_css('.notepad')).to be_present
    end

    it 'shows an unavailable state' do
      get member_jobs_path(member)
      expect(response.parsed_body.at_css('.weather-forecast-unavailable')).to be_present
    end
  end
end
