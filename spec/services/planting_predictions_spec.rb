# frozen_string_literal: true

require 'rails_helper'

describe PlantingPredictions do
  let(:crop) { create(:crop, median_days_to_first_harvest: 20, median_days_to_last_harvest: 40, median_lifespan: 50) }
  let(:planted_at) { Date.new(2026, 3, 1) }
  let(:planting) { create(:planting, crop:, planted_at:) }

  describe '.refresh' do
    before { described_class.refresh(planting) }

    it('saves the first harvest') { expect(planting.reload.first_harvest_predicted_at).to eq planted_at + 20 }
    it('saves the last harvest') { expect(planting.reload.last_harvest_predicted_at).to eq planted_at + 40 }
    it('saves the finish') { expect(planting.reload.finish_predicted_at).to eq planted_at + 50 }
  end

  describe '#dates' do
    subject(:dates) { described_class.new(planting).dates }

    context 'without a planting date' do
      let(:planting) { create(:planting, crop:, planted_at: nil) }

      it { is_expected.to eq described_class::DATES.index_with(nil) }
    end

    context 'when the planting failed' do
      let(:planting) { create(:planting, crop:, planted_at:, failed: true) }

      it('has no finish') { expect(dates[:finish_predicted_at]).to be_nil }
    end

    context 'when the harvests run past the median lifespan' do
      let(:crop) { create(:crop, median_days_to_last_harvest: 80, median_lifespan: 50) }

      it('finishes after the last harvest') { expect(dates[:finish_predicted_at]).to eq planted_at + 80 }
    end

    context 'when the crop has no usual lifespan' do
      let(:crop) { create(:crop, median_days_to_first_harvest: 20, median_lifespan: nil) }

      it('has no finish') { expect(dates[:finish_predicted_at]).to be_nil }
    end
  end
end
