# frozen_string_literal: true

require 'rails_helper'

describe RefreshPlantingPredictionsJob do
  let(:crop) { create(:crop, median_days_to_first_harvest: 20) }
  let(:planting) { create(:planting, crop:, planted_at: Date.new(2026, 3, 1)) }

  it 'saves the planting predictions' do
    described_class.perform_now(planting)
    expect(planting.reload.first_harvest_predicted_at).to eq Date.new(2026, 3, 21)
  end

  describe 'when a planting changes' do
    include ActiveJob::TestHelper

    it 'is queued by a new planting' do
      expect { planting }.to have_enqueued_job(described_class)
    end

    it 'is queued when the planting date changes' do
      planting
      expect { planting.update!(planted_at: Date.new(2026, 4, 1)) }.to have_enqueued_job(described_class).with(planting)
    end

    it 'is not queued by an unrelated change' do
      planting
      expect { planting.update!(description: 'Near the fence') }.not_to have_enqueued_job(described_class)
    end
  end
end
