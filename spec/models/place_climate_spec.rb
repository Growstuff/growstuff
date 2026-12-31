# frozen_string_literal: true

require 'rails_helper'

describe PlaceClimate do
  subject(:climate) { described_class.new(months, today:) }

  let(:today) { Date.new(2026, 12, 20) }
  # Two past years of every month: 100 mm of rain, 17 degrees in the air and 15 in the soil, with July the coldest.
  let(:past) do
    [2024, 2025].flat_map do |year|
      (1..12).map do |month|
        build(:climate_month, year:, month:, days: Time.days_in_month(month, year), rain_mm: month == 7 ? 150.0 : 100.0,
                              temp_mean_c: month == 7 ? 9.0 : 17.0, soil_temp_c: 15.0,
                              temp_max_c: 25.0 + month, temp_max_on: Date.new(year, month, 5),
                              temp_min_c: 10.0 - month, temp_min_on: Date.new(year, month, 9))
      end
    end
  end
  # The latest weather: October and November whole, and 15 days of December.
  let(:latest) do
    [[10, 31, 100.0, 18.0], [11, 30, 80.0, 18.0], [12, 15, 60.0, 16.0]].map do |month, days, rain, air|
      build(:climate_month, year: 2026, month:, days:, rain_mm: rain, temp_mean_c: air, soil_temp_c: 15.0,
                            temp_max_c: 20.0, temp_max_on: Date.new(2026, month, 3))
    end
  end
  let(:months) { past + latest }

  it 'counts the complete years it goes by' do
    expect(climate.years_held).to eq 2
  end

  it 'has the latest weather from the start of the last twelve months' do
    expect(climate.latest_from).to eq Date.new(2026, 10, 1)
  end

  describe '#usual' do
    it 'averages a month over the years held' do
      expect(climate.usual(:rain)[7]).to eq 150.0
    end

    it 'leaves this year out' do
      expect(climate.usual(:air)[3]).to eq 17.0
    end
  end

  describe '#latest' do
    it 'has the months so far' do
      expect(climate.latest(:rain)).to eq(Date.new(2026, 10, 1) => 100.0, Date.new(2026, 11, 1) => 80.0, Date.new(2026, 12, 1) => 60.0)
    end

    context 'when the new year starts' do
      let(:today) { Date.new(2027, 1, 1) }

      it 'still has the months of last year' do
        expect(climate.latest(:rain).keys.last).to eq Date.new(2026, 12, 1)
      end

      it 'still has a comparison' do
        expect(climate.rain_comparison).to eq :close
      end
    end

    context 'when a year has gone by' do
      let(:today) { Date.new(2027, 10, 1) }

      it 'leaves out the month twelve months ago' do
        expect(climate.latest_from).to eq Date.new(2026, 11, 1)
      end
    end
  end

  describe 'the rain' do
    it 'adds up the usual year' do
      expect(climate.usual_rain_for_year).to eq 1250.0
    end

    it 'adds up the latest months' do
      expect(climate.latest_rain).to eq 240.0
    end

    it 'adds up what usually falls in them, scaling the month the data stops in' do
      expect(climate.usual_rain).to be_within(0.1).of(248.4)
    end

    it 'is close to usual when they are about as wet' do
      expect(climate.rain_comparison).to eq :close
    end

    context 'with a dry year' do
      let(:latest) { [build(:climate_month, year: 2026, month: 1, days: 31, rain_mm: 40.0)] }

      it { expect(climate.rain_comparison).to eq :drier }
    end

    context 'with a wet year' do
      let(:latest) { [build(:climate_month, year: 2026, month: 1, days: 31, rain_mm: 200.0)] }

      it { expect(climate.rain_comparison).to eq :wetter }
    end
  end

  describe 'the latest 30 days' do
    subject(:climate) { described_class.new(months, today:, recent:) }

    # From 20 June to 19 July: 11 days of a June that is usually 17 degrees and 19 of a July that is usually 9.
    let(:recent) { build(:climate_recent, starts_on: Date.new(2026, 6, 20), ends_on: Date.new(2026, 7, 19), temp_mean_c: 13.4) }

    it 'has the average' do
      expect(climate.air_recent).to eq 13.4
    end

    it 'takes the usual for each day from its month' do
      expect(climate.air_recent_usual).to eq 11.9
    end

    it 'finds the difference' do
      expect(climate.air_recent_difference).to eq 1.5
    end

    it 'is warmer than usual for a difference over a degree' do
      expect(climate.air_recent_comparison).to eq :warmer
    end

    it 'has the dates' do
      expect(climate.recent_dates).to eq Date.new(2026, 6, 20)..Date.new(2026, 7, 19)
    end

    context 'with an average a little below usual' do
      let(:recent) { build(:climate_recent, starts_on: Date.new(2026, 6, 20), ends_on: Date.new(2026, 7, 19), temp_mean_c: 11.4) }

      it { expect(climate.air_recent_comparison).to eq :a_little_cooler }
    end

    context 'without the latest 30 days' do
      let(:recent) { nil }

      it { expect(climate.air_recent_comparison).to be_nil }
    end
  end

  describe 'the air temperature' do
    it 'averages the latest months, weighted by the days' do
      expect(climate.latest_air).to eq 17.6
    end

    it 'finds what it usually is in them' do
      expect(climate.usual_air).to eq 17.0
    end

    it 'finds the difference' do
      expect(climate.air_difference).to eq 0.6
    end

    it 'is a little warmer than usual for a difference under a degree' do
      expect(climate.air_comparison).to eq :a_little_warmer
    end

    context 'with a year over a degree colder' do
      let(:latest) { [build(:climate_month, year: 2026, month: 1, days: 31, temp_mean_c: 15.0)] }

      it { expect(climate.air_comparison).to eq :cooler }
    end

    context 'with a year as warm as usual' do
      let(:latest) { [build(:climate_month, year: 2026, month: 1, days: 31, temp_mean_c: 17.1)] }

      it { expect(climate.air_comparison).to eq :close }
    end
  end

  describe '#extreme_month' do
    it 'finds the wettest month' do
      expect(climate.extreme_month(:rain, :most)).to eq [7, 150.0]
    end

    it 'finds the coldest month' do
      expect(climate.extreme_month(:air, :least)).to eq [7, 9.0]
    end
  end

  describe '#record_month' do
    let(:latest) { [build(:climate_month, year: 2026, month: 1, days: 31, rain_mm: 400.0)] }

    it 'finds the wettest month on record, and its year' do
      expect(climate.record_month(:rain, :most).to_a).to eq [1, 2026, 400.0]
    end

    it 'finds the driest month on record, the first of equal months winning' do
      expect(climate.record_month(:rain, :least).to_a).to eq [1, 2024, 100.0]
    end

    context 'with a part month this year' do
      let(:latest) { [build(:climate_month, year: 2026, month: 3, days: 15, rain_mm: 5.0)] }

      it 'leaves the part month out' do
        expect(climate.record_month(:rain, :least).to_a).to eq [1, 2024, 100.0]
      end
    end
  end

  describe '#record' do
    it 'finds the hottest day, and when, the first of equal days winning' do
      expect(climate.record(:hottest_day).to_a).to eq [37.0, Date.new(2024, 12, 5)]
    end

    it 'finds the coldest night, and when' do
      expect(climate.record(:coldest_night).to_a).to eq [-2.0, Date.new(2024, 12, 9)]
    end

    it 'finds the hottest day of the last twelve months' do
      expect(climate.latest_record(:hottest_day).value).to eq 20.0
    end
  end

  context 'with none of the last twelve months' do
    let(:latest) { [] }

    it 'has no comparison' do
      expect(climate.rain_comparison).to be_nil
    end
  end

  describe '.for' do
    let(:place) { Place.new(-41.29, 174.78) }

    it 'is nil with no months for the place' do
      expect(described_class.for(place)).to be_nil
    end

    it 'is a climate with them' do
      create(:climate_month, latitude: -41.25, longitude: 174.75)
      expect(described_class.for(place)).to be_a described_class
    end
  end
end
