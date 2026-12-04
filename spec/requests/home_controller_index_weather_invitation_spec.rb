# frozen_string_literal: true

require 'rails_helper'

describe HomeController, '#index weather invitation', flipper: :planting_weather do
  subject(:page) { Capybara.string(response.body) }

  let(:member) { create(:london_member) }

  before do
    Rails.cache.clear
    sign_in member
  end

  context 'with a location and no weather yet' do
    before { get root_path }

    it { is_expected.to have_css('.weather-invitation .weather-invitation-card', count: 3) }
    it { is_expected.to have_css('.weather-invitation', text: 'loading the weather history for your garden in Greenwich') }
  end

  context 'with frost dates for the place' do
    before do
      create(:frost_stat, latitude: 51.5, longitude: 0.0, threshold_c: FrostCalculator::FROST_DANGER_C)
      get root_path
    end

    it { is_expected.to have_link(href: place_path('Greenwich, UK')) }
    it { is_expected.to have_css('.weather-invitation-icon--frost') }
  end

  context 'without a location', :aggregate_failures do
    let(:member) { create(:member, location: nil, latitude: nil, longitude: nil) }

    before { get root_path }

    it { is_expected.to have_css('.weather-invitation .weather-invitation-card', count: 3) }
  end

  context 'when the weather feature is off', flipper: [] do
    before { get root_path }

    it { is_expected.to have_no_css('.weather-invitation') }
  end

  context 'with a live forecast but no historical weather' do
    before do
      days = [{ date: Date.new(2026, 12, 3), temp_min_c: 3, temp_max_c: 12, rainfall_mm: 25, weather_code: 95 }]
      allow(WeatherForecast).to receive(:for).with(member).and_return(WeatherForecast.new('Greenwich', days))
      get root_path
    end

    it 'shows the forecast summary' do
      expect(page).to have_css('.weather-invitation .weather-forecast--summary')
    end

    it 'keeps the historical introduction visible' do
      expect(page).to have_css('.weather-invitation-intro')
    end

    it 'includes adverse conditions' do
      expect(page).to have_css('.weather-forecast-hazards li', count: 2)
    end

    it 'does not present historical loading cards as the forecast' do
      expect(page).to have_no_css('.weather-invitation-card')
    end

    context 'when historical weather is ready' do
      before do
        create(:frost_stat, latitude: 51.5, longitude: 0.0, threshold_c: FrostCalculator::FROST_DANGER_C)
        get root_path
      end

      it 'shows the ready introduction alongside the forecast' do
        intro = I18n.t('home.weather_invitation.intro.ready', place: 'Greenwich')
        expect(page).to have_css('.weather-invitation-intro', text: intro)
      end

      it 'keeps the historical cards visible alongside the forecast' do
        expect(page).to have_css('.weather-invitation-card', count: 3)
      end

      it 'puts the historical introduction before the forecast' do
        expect(page).to have_css('.weather-invitation-body > .weather-invitation-history:first-child .weather-invitation-intro')
      end

      it 'groups history and forecast into the combined layout' do
        expect(page).to have_css('.weather-invitation-body--combined > .weather-invitation-forecast')
      end

      it 'keeps the place link with the historical cards' do
        expect(page).to have_css('.weather-invitation-history .weather-invitation-actions a')
      end

      it 'uses a subordinate heading for the forecast' do
        expect(page).to have_css('.weather-invitation-forecast h3.weather-forecast-title')
      end
    end
  end
end
