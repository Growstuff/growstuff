# frozen_string_literal: true

require 'rails_helper'

describe GardenerTypes do
  subject(:result) { described_class.new(population).for(:gardener) }

  # A member who qualifies for nothing.
  let(:quiet) do
    { joined_in_period: false, planted_before: true, plantings: 3, harvests: 0, crops_planted: 3, new_crops: 0,
      top_crop_plantings: 1, succession_run: 1, seeds_saved: 0, seeds_passed_on: 0, perennial_plantings: 0,
      active_months: 2, busiest_sprint: 1, neighbourly: 0, harvests_measured: 0, plantings_dated: 0,
      plantings_photographed: 0, planned_jobs: 0, planned_jobs_done: 0, observations: 0, observed_plantings: 0 }
  end
  let(:gardener) { quiet }
  let(:population) { { gardener:, other: quiet, another: quiet } }

  shared_examples 'a type' do |type, qualifying, falling_short|
    context "when passing the #{type} minimums" do
      let(:gardener) { quiet.merge(qualifying) }

      it { expect(result[:gardener_type]).to eq type }
    end

    context "when short of the #{type} minimums" do
      let(:gardener) { quiet.merge(falling_short) }

      it { expect(result[:gardener_type]).not_to eq type }
    end
  end

  it_behaves_like 'a type', 'experimenter',
                  { new_crops: 5, crops_planted: 20, plantings: 20 },
                  { new_crops: 5, crops_planted: 21, plantings: 21 }
  it_behaves_like 'a type', 'devotee',
                  { plantings: 6, crops_planted: 4, top_crop_plantings: 3 },
                  { plantings: 6, crops_planted: 5, top_crop_plantings: 2 }
  it_behaves_like 'a type', 'harvester',
                  { plantings: 10, harvests: 30 },
                  { plantings: 11, harvests: 30 }
  it_behaves_like 'a type', 'succession_sower', { succession_run: 3 }, { succession_run: 2 }
  it_behaves_like 'a type', 'seed_saver', { seeds_saved: 3, seeds_passed_on: 2 }, { seeds_saved: 4 }
  it_behaves_like 'a type', 'perennial_planner',
                  { plantings: 10, perennial_plantings: 4 },
                  { plantings: 11, perennial_plantings: 4 }
  it_behaves_like 'a type', 'year_rounder', { active_months: 10 }, { active_months: 9 }
  it_behaves_like 'a type', 'season_sprinter',
                  { plantings: 10, crops_planted: 10, busiest_sprint: 7 },
                  { plantings: 10, crops_planted: 10, busiest_sprint: 6 }
  it_behaves_like 'a type', 'neighbourly_one', { neighbourly: 10 }, { neighbourly: 9 }
  it_behaves_like 'a type', 'organiser',
                  { planned_jobs: 14, planned_jobs_done: 10 },
                  { planned_jobs: 15, planned_jobs_done: 10 }
  it_behaves_like 'a type', 'observer',
                  { observations: 10, observed_plantings: 3 },
                  { observations: 10, observed_plantings: 2 }
  it_behaves_like 'a type', 'record_keeper',
                  { plantings: 10, crops_planted: 10, harvests: 10, harvests_measured: 8, plantings_dated: 6,
                    plantings_photographed: 6 },
                  { plantings: 10, crops_planted: 10, harvests: 10, harvests_measured: 8, plantings_dated: 6,
                    plantings_photographed: 5 }

  context 'when an experimenter is in their first year of planting' do
    let(:gardener) { quiet.merge(new_crops: 5, crops_planted: 5, plantings: 5, planted_before: false) }

    it { expect(result[:gardener_type]).to eq GardenerTypes::STEADY }
  end

  context 'when qualifying for nothing' do
    it { expect(result[:gardener_type]).to eq GardenerTypes::STEADY }
  end

  context 'when joined in the period' do
    let(:gardener) { quiet.merge(joined_in_period: true, neighbourly: 12) }

    it 'is a new shoot whatever else they qualify for' do
      expect(result[:gardener_type]).to eq GardenerTypes::NEW_SHOOT
    end

    it 'keeps what they qualified for as the runner-up' do
      expect(result[:runner_up_type]).to eq 'neighbourly_one'
    end
  end

  context 'when two types qualify' do
    let(:population) do
      { gardener:, other: quiet.merge(active_months: 12), another: quiet.merge(neighbourly: 20) }
    end
    let(:gardener) { quiet.merge(active_months: 11, neighbourly: 30) }

    it 'gives the type with the higher percentile' do
      expect(result[:gardener_type]).to eq 'neighbourly_one'
    end

    it 'gives the other as runner-up at the 75th percentile or above' do
      expect(result[:runner_up_type]).to be_nil
    end
  end

  context 'when two types tie on percentile' do
    let(:population) do
      { gardener:, other: quiet.merge(active_months: 10), another: quiet }
    end
    let(:gardener) { quiet.merge(active_months: 12, neighbourly: 30) }

    it 'gives the type fewer members qualified for' do
      expect(result[:gardener_type]).to eq 'neighbourly_one'
    end

    it 'gives the other as runner-up' do
      expect(result[:runner_up_type]).to eq 'year_rounder'
    end
  end

  describe '#percentile' do
    subject(:types) { described_class.new(population) }

    let(:population) { (1..4).index_with { |n| quiet.merge(neighbourly: n * 10) } }

    it 'is the share of active members scoring the same or less' do
      expect((1..4).map { |n| types.percentile('neighbourly_one', n) }).to eq [25.0, 50.0, 75.0, 100.0]
    end
  end
end
