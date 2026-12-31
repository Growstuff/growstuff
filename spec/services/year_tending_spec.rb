# frozen_string_literal: true

require 'rails_helper'

describe YearTending do
  include ActiveSupport::Testing::TimeHelpers

  subject(:tending) { described_class.new(member, Date.new(2025, 1, 1)..Date.new(2025, 12, 31)) }

  let(:member) { create(:member) }
  let(:planting) { create(:planting, owner: member, garden: member.gardens.first, planted_at: Date.new(2025, 2, 1)) }
  let(:in_period) { Time.zone.local(2025, 6, 1, 12) }

  describe '#jobs_done' do
    it 'has jobs crossed off in the period' do
      job = travel_to(in_period) { create(:job, owner: member, finished: true) }
      expect(tending.jobs_done).to eq [job]
    end

    it 'goes by the due date when when it was crossed off is not known' do
      job = create(:job, :finished_without_time, owner: member, due_date: Date.new(2025, 3, 1))
      expect(tending.jobs_done).to eq [job]
    end

    it 'leaves out jobs not done' do
      create(:job, owner: member, due_date: Date.new(2025, 3, 1))
      expect(tending.jobs_done).to be_empty
    end
  end

  describe '#type_metrics' do
    before do
      travel_to(in_period) { create(:job, owner: member, due_date: Date.new(2025, 3, 1), finished: true) }
      create(:job, owner: member, due_date: Date.new(2025, 4, 1))
      travel_to(in_period) { create(:job, owner: member, finished: true) }
      create_list(:observation, 2, planting:, observed_at: in_period)
    end

    it 'counts the jobs due in the period and those of them done' do
      expect(tending.type_metrics.values_at(:planned_jobs, :planned_jobs_done)).to eq [2, 1]
    end

    it 'counts the observations and the plantings observed' do
      expect(tending.type_metrics.values_at(:observations, :observed_plantings)).to eq [2, 1]
    end
  end

  describe '#most_observed_kind' do
    it 'is what was noticed most often' do
      create_list(:observation, 2, planting:, kind: 'flowering', observed_at: in_period)
      create(:observation, planting:, kind: 'wilting', observed_at: in_period)
      expect(tending.most_observed_kind).to eq(kind: 'flowering', observations: 2)
    end
  end

  describe '#for_plantings' do
    it 'counts the jobs done for those plantings' do
      travel_to(in_period) { create(:job, :planting, owner: member, planting:, finished: true) }
      expect(tending.for_plantings([planting.id])[:jobs_done]).to eq 1
    end
  end
end
