# frozen_string_literal: true

require 'rails_helper'

describe JobsController, '#index forecast', flipper: :planting_weather do
  let(:member) { create(:london_member) }
  let(:days) do
    14.times.map do |offset|
      { date: Date.current + offset, temp_min_c: -1, temp_max_c: 8, rainfall_mm: 22, weather_code: 95 }
    end
  end
  let(:forecast) { WeatherForecast.new('Greenwich', days) }

  before do
    allow(WeatherForecast).to receive_messages(for: forecast, cached_for: forecast)
    sign_in member
  end

  it 'puts weather inline with the section heading' do
    get member_jobs_path(member)
    expect(response.parsed_body.at_css('.notepad-group-today .notepad-heading .notepad-weather')).to be_present
  end

  it 'keeps the full-width notepad' do
    get member_jobs_path(member)
    expect(response.parsed_body.at_css('.col-12 > .notepad')).to be_present
  end

  it 'indicates adverse weather without an alert panel' do
    get member_jobs_path(member)
    expect(response.parsed_body.at_css('.notepad-group-today .notepad-weather-caution')).to be_present
  end

  it 'does not use personal forecasts on another member’s list' do
    expect(WeatherForecast).not_to receive(:for)
    get member_jobs_path(create(:member))
  end

  it 'does not show weather for undated sections' do
    get member_jobs_path(member)
    expect(response.parsed_body.at_css('.notepad-group-someday .notepad-weather')).to be_nil
  end

  it 'removes the large weather sidebar' do
    get member_jobs_path(member)
    expect(response.parsed_body.at_css('.jobs-forecast')).to be_nil
  end

  it 'does not fetch forecasts for data exports' do
    expect(WeatherForecast).not_to receive(:for)
    get member_jobs_path(member, format: :json)
  end

  it 'does not fetch forecasts when updating notepad groups' do
    expect(WeatherForecast).not_to receive(:for)
    get member_jobs_path(member), xhr: true
  end

  it 'retains cached weather when refreshing notepad groups' do
    get member_jobs_path(member), xhr: true
    expect(response.parsed_body.at_css('.notepad-group-today .notepad-weather')).to be_present
  end

  it 'retains cached weather after adding a job' do
    post jobs_path, params: { job: { name: 'Water the garden' } }, xhr: true
    expect(response.parsed_body.at_css('.notepad-group-today .notepad-weather')).to be_present
  end

  it 'retains cached weather after completing a job' do
    job = create(:job, owner: member)
    patch job_path(job), params: { job: { finished: true } }, xhr: true
    expect(response.parsed_body.at_css('.notepad-group-today .notepad-weather')).to be_present
  end

  context 'when signed out' do
    before { sign_out member }

    it 'does not fetch a forecast' do
      expect(WeatherForecast).not_to receive(:for)
      get jobs_path
    end
  end

  context 'when the weather feature is off', flipper: [] do
    it 'does not fetch a forecast' do
      expect(WeatherForecast).not_to receive(:for)
      get member_jobs_path(member)
    end

    it 'does not show weather in the headers' do
      get member_jobs_path(member)
      expect(response.parsed_body.at_css('.notepad-weather')).to be_nil
    end

    it 'does not read cached forecasts on an AJAX refresh' do
      expect(WeatherForecast).not_to receive(:cached_for)
      get member_jobs_path(member), xhr: true
    end

    it 'does not read cached forecasts when adding a job' do
      expect(WeatherForecast).not_to receive(:cached_for)
      post jobs_path, params: { job: { name: 'Water the garden' } }, xhr: true
    end

    it 'does not read cached forecasts when completing a job' do
      job = create(:job, owner: member)
      expect(WeatherForecast).not_to receive(:cached_for)
      patch job_path(job), params: { job: { finished: true } }, xhr: true
    end

    context 'when enabled for this member only' do
      before { Flipper.enable_actor(:planting_weather, member) }

      it 'shows the forecast for the granted member' do
        get member_jobs_path(member)
        expect(response.parsed_body.at_css('.notepad-weather')).to be_present
      end

      it 'keeps the forecast when refreshing their jobs' do
        get member_jobs_path(member), xhr: true
        expect(response.parsed_body.at_css('.notepad-weather')).to be_present
      end
    end

    context 'when enabled for another member only' do
      before { Flipper.enable_actor(:planting_weather, create(:member)) }

      it 'does not show weather to an ungranted member' do
        get member_jobs_path(member)
        expect(response.parsed_body.at_css('.notepad-weather')).to be_nil
      end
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

    it 'leaves the headers uncluttered' do
      get member_jobs_path(member)
      expect(response.parsed_body.at_css('.notepad-weather')).to be_nil
    end
  end

  context 'with fog but no extreme weather' do
    let(:days) do
      [{ date: Date.current, temp_min_c: 13.5, temp_max_c: 24.9, rainfall_mm: 0, weather_code: 45 }]
    end

    it 'leaves out the condition label' do
      get member_jobs_path(member)
      expect(response.parsed_body.at_css('.notepad-weather-condition')).to be_nil
    end

    it 'keeps the temperature and rainfall figures' do
      get member_jobs_path(member)
      expect(response.parsed_body.at_css('.notepad-group-today .notepad-weather-rain')).to be_present
    end

    it 'does not include a caution' do
      get member_jobs_path(member)
      expect(response.parsed_body.at_css('.notepad-weather-caution')).to be_nil
    end
  end
end
