# frozen_string_literal: true

require 'rails_helper'

describe JobsCompletedBy do
  subject(:matches) { described_class.call(record, member) }

  let(:member) { create(:member) }
  let(:planting) { create(:planting, owner: member) }
  let(:record) { planting }
  let(:job) { create(:job, owner: member, action: 'plant', jobbable: planting.crop) }

  it 'offers a job to plant the crop' do
    expect(matches).to include(job)
  end

  it 'does not finish the job automatically' do
    job
    matches.load
    expect(job.reload).not_to be_finished
  end

  context 'when the job is finished' do
    it 'does not offer it again' do
      job.update!(finished: true)
      expect(matches).not_to include(job)
    end
  end

  context 'when another member has the same job' do
    it 'does not offer their job' do
      other_job = create(:job, action: 'plant', jobbable: planting.crop)
      expect(matches).not_to include(other_job)
    end
  end

  context 'when the job specifies a garden' do
    it 'offers a job in the same garden' do
      job.update!(garden: planting.garden)
      expect(matches).to include(job)
    end

    it 'does not offer a job in another garden' do
      job.update!(garden: create(:garden, owner: member))
      expect(matches).not_to include(job)
    end
  end

  context 'when sowing from a seed packet' do
    let(:seed) { create(:seed, owner: member, crop: planting.crop) }

    it 'offers a job to sow that packet' do
      planting.update!(parent_seed: seed)
      seed_job = create(:job, owner: member, action: 'plant', jobbable: seed)
      expect(matches).to include(seed_job)
    end

    it 'does not offer a job for another packet of the same crop' do
      seed_job = create(:job, owner: member, action: 'plant', jobbable: seed)
      expect(matches).not_to include(seed_job)
    end
  end

  context 'when recording a harvest' do
    let(:record) { build(:harvest, owner: member, planting:) }
    let(:job) { create(:job, owner: member, action: 'harvest', jobbable: planting) }

    it 'offers a job to harvest from that planting' do
      expect(matches).to include(job)
    end

    it 'does not offer a different action' do
      job.update!(action: nil)
      expect(matches).not_to include(job)
    end

    it 'does not offer a job for another planting' do
      job.update!(jobbable: create(:planting, owner: member, crop: planting.crop))
      expect(matches).not_to include(job)
    end

    context 'without a planting' do
      let(:record) { build(:harvest, owner: member, planting: nil) }

      it 'offers no jobs' do
        job
        expect(matches).to be_empty
      end
    end
  end
end
