# frozen_string_literal: true

require 'rails_helper'

describe FourSeasons do
  subject(:four_seasons) { described_class.new(today:, latitude:) }

  let(:today) { Date.new(2026, 12, 31) }
  let(:latitude) { -41.3 }

  describe '#seasons' do
    subject(:seasons) { four_seasons.seasons }

    it 'has the last two seasons, this one and the one to come' do
      expect(seasons.map(&:name)).to eq %i(winter spring summer autumn)
    end

    it 'gives the years of a season that runs over new year' do
      expect(seasons.map(&:years)).to eq %w(2026 2026 2026–27 2027)
    end

    context 'when in the northern hemisphere' do
      let(:latitude) { 51.5 }

      it 'has the seasons of that hemisphere' do
        expect(seasons.map(&:name)).to eq %i(summer autumn winter spring)
      end
    end

    context 'without a latitude' do
      let(:latitude) { nil }

      it 'names no seasons' do
        expect(seasons.map(&:name)).to eq [nil] * 4
      end
    end
  end

  describe '#months' do
    subject(:months) { four_seasons.months }

    it 'runs for twelve months from the start of the season before last' do
      expect(months).to eq((0...12).map { |count| Date.new(2026, 6, 1) >> count })
    end

    context 'when the new year starts' do
      let(:today) { Date.new(2027, 1, 1) }

      it 'stays where it was' do
        expect(months.first).to eq Date.new(2026, 6, 1)
      end
    end

    context 'when a season ends' do
      let(:today) { Date.new(2027, 3, 1) }

      it 'moves along a season' do
        expect(months.first).to eq Date.new(2026, 9, 1)
      end
    end
  end

  describe '#now?' do
    it 'picks out the month we are in' do
      expect(four_seasons.months.select { |month| four_seasons.now?(month) }).to eq [Date.new(2026, 12, 1)]
    end
  end
end
