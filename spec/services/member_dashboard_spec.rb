# frozen_string_literal: true

require 'rails_helper'

describe MemberDashboard do
  subject(:dashboard) { described_class.new(member, today: Date.new(2026, 10, 12)) }

  let(:member) { create(:member) }
  let(:garden) { member.gardens.first }

  describe '#stage' do
    it 'is new when nothing is planted' do
      expect(dashboard.stage).to eq :new
    end

    it 'is novice in the first year of data' do
      create(:planting, owner: member, garden:, planted_at: Date.new(2026, 9, 1))
      expect(dashboard.stage).to eq :novice
    end

    it 'is veteran once the first planting is over a year old' do
      create(:planting, owner: member, garden:, planted_at: 3.years.ago)
      expect(dashboard.stage).to eq :veteran
    end
  end

  describe '#plantings_count' do
    before do
      # The first and last days of the last twelve months, and the day before them.
      [Date.new(2025, 10, 13), Date.new(2026, 10, 12), Date.new(2025, 10, 12)].each do |planted_at|
        create(:planting, owner: member, garden:, planted_at:)
      end
    end

    it 'counts the last twelve months' do
      expect(dashboard.plantings_count).to eq 2
    end

    it 'counts the twelve months before those' do
      expect(dashboard.plantings_count(years_back: 1)).to eq 1
    end

    it 'says how many more there were than in those' do
      expect(dashboard.change_in(:plantings_count)).to eq 1
    end
  end

  describe '#kilograms' do
    before do
      create(:harvest, owner: member, harvested_at: Date.new(2026, 3, 1), weight_quantity: 2, weight_unit: 'kg')
      create(:harvest, owner: member, harvested_at: Date.new(2026, 4, 1), weight_quantity: nil)
      create(:harvest, owner: member, harvested_at: Date.new(2025, 4, 1), weight_quantity: 5, weight_unit: 'kg')
    end

    it 'adds up what was weighed in the last twelve months' do
      expect(dashboard.kilograms).to eq 2
    end
  end

  describe '#seed_varieties' do
    let(:crop) { create(:crop) }

    before { 2.times { create(:seed, owner: member, crop:) } }

    it 'counts two packets of a crop once' do
      expect(dashboard.seed_varieties).to eq 1
    end
  end

  describe '#first_year_months' do
    subject(:months) { dashboard.first_year_months }

    before { create(:planting, owner: member, garden:, planted_at:) }

    context 'with a first planting last November' do
      let(:planted_at) { Date.new(2025, 11, 20) }

      it 'runs for twelve months from then' do
        expect(months).to eq((0...12).map { |count| Date.new(2025, 11, 1) >> count })
      end
    end

    context 'with a first planting later in this month a year ago' do
      let(:planted_at) { Date.new(2025, 10, 20) }

      it 'runs on to the month we are in' do
        expect(months.last).to eq Date.new(2026, 10, 1)
      end
    end
  end

  describe '#band' do
    it 'is ten degrees centred to the nearest five' do
      member.latitude = -41.3
      expect(dashboard.band).to eq(-45..-35)
    end
  end

  describe '#easy_to_sow' do
    let(:crop) { create(:crop, name: 'broad bean') }

    before do
      allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
      member.update_columns(latitude: -41.3, longitude: 174.7)
      other = create(:garden)
      other.update_columns(latitude: -40.0, longitude: 174.0)
      create(:planting, crop:, garden: other, owner: other.owner, planted_at: Date.new(2024, 10, 3))
    end

    it 'suggests what gardeners at that latitude are planting this month' do
      expect(dashboard.easy_to_sow).to eq [crop]
    end

    it 'leaves out crops they said are not for them' do
      create(:crop_dismissal, member:, crop:)
      expect(dashboard.easy_to_sow).to eq []
    end

    it 'leaves out crops they are already growing' do
      create(:planting, owner: member, garden:, crop:, planted_at: Date.new(2026, 9, 1))
      expect(dashboard.easy_to_sow).to eq []
    end

    it 'counts what they have hidden' do
      create(:crop_dismissal, member:, crop:)
      expect(dashboard.dismissed_count).to eq 1
    end
  end
end
