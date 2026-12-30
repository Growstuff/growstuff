# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Job do
  include ActiveSupport::Testing::TimeHelpers

  describe '.active' do
    subject(:active) { described_class.active }

    it 'has jobs that are not finished' do
      expect(active).to include(create(:job, finished: false))
    end

    it 'has jobs that were never crossed off or put back' do
      expect(active).to include(create(:job, finished: nil))
    end

    it 'leaves out jobs that are finished' do
      expect(active).not_to include(create(:job, finished: true))
    end
  end

  describe '#crop_job_step' do
    subject(:job) { create(:job, crop_job_step: step) }

    let(:step) { create(:crop_job_step) }

    it 'is the template step the job was made from' do
      expect(job.reload.crop_job_step).to eq step
    end

    it 'is optional' do
      expect(build(:job, crop_job_step: nil)).to be_valid
    end

    context 'when the step is deleted' do
      before do
        job
        step.destroy
      end

      it 'leaves the job' do
        expect(job.reload.crop_job_step).to be_nil
      end
    end
  end

  describe '#action' do
    subject(:job) { build(:job, owner:, action:, jobbable:) }

    let(:owner) { create(:member) }
    let(:action) { 'plant' }
    let(:jobbable) { create(:crop) }

    it { is_expected.to be_valid }

    it 'is optional' do
      expect(build(:job, action: nil)).to be_valid
    end

    context 'with an action that does not exist' do
      let(:action) { 'bury' }

      it { is_expected.not_to be_valid }
    end

    context 'when planting seeds' do
      let(:jobbable) { create(:seed, owner:) }

      it { is_expected.to be_valid }
    end

    context 'when planting a planting' do
      let(:jobbable) { create(:planting, owner:) }

      it { is_expected.not_to be_valid }
    end

    context 'when planting with nothing to plant' do
      let(:jobbable) { nil }

      it { is_expected.not_to be_valid }
    end

    context 'when harvesting a crop' do
      let(:action) { 'harvest' }

      it { is_expected.to be_valid }
    end

    context 'when harvesting a planting' do
      let(:action) { 'harvest' }
      let(:jobbable) { create(:planting, owner:) }

      it { is_expected.to be_valid }
    end

    context 'when harvesting seeds' do
      let(:action) { 'harvest' }
      let(:jobbable) { create(:seed, owner:) }

      it { is_expected.not_to be_valid }
    end
  end

  describe '#jobbable' do
    subject(:job) { build(:job, owner:, jobbable:) }

    let(:owner) { create(:member) }

    context 'with one of the owner\'s plantings' do
      let(:jobbable) { create(:planting, owner:) }

      it { is_expected.to be_valid }

      it 'is about that planting' do
        expect(job.planting).to eq jobbable
      end
    end

    context 'with some of the owner\'s seeds' do
      let(:jobbable) { create(:seed, owner:) }

      it { is_expected.to be_valid }
    end

    context 'with a crop' do
      let(:jobbable) { create(:crop) }

      it { is_expected.to be_valid }

      it 'is not about a planting' do
        expect(job.planting).to be_nil
      end
    end

    context 'with another member\'s planting' do
      let(:jobbable) { create(:planting) }

      it { is_expected.not_to be_valid }
    end

    context 'with a planting in a garden the owner collaborates on' do
      let(:garden) { create(:garden) }
      let(:jobbable) { create(:planting, garden:, owner: garden.owner) }

      before { create(:garden_collaborator, garden:, member: owner) }

      it { is_expected.to be_valid }
    end

    context 'with a planting in a garden the owner owns, planted by a collaborator' do
      let(:garden) { create(:garden, owner:) }
      let(:collaborator) { create(:member) }
      let(:jobbable) { create(:planting, garden:, owner: collaborator) }

      before { create(:garden_collaborator, garden:, member: collaborator) }

      it { is_expected.to be_valid }
    end

    context 'with something that cannot have jobs' do
      let(:jobbable) { create(:garden, owner:) }

      it { is_expected.not_to be_valid }
    end

    context 'with a planting that is not there' do
      let(:jobbable) { nil }

      before { job.assign_attributes(jobbable_type: 'Planting', jobbable_id: 0) }

      it { is_expected.not_to be_valid }

      it 'says the job needs something to be about' do
        job.validate
        expect(job.errors[:jobbable]).to eq ['must exist']
      end
    end

    context 'with a type and no id' do
      let(:jobbable) { nil }

      before { job.assign_attributes(jobbable_type: 'Crop', jobbable_id: nil) }

      it { is_expected.not_to be_valid }
    end
  end

  describe '#mentions' do
    subject(:job) { build(:job, owner:, mentions: [{ 'type' => target.class.name, 'id' => target.id }]) }

    let(:owner) { create(:member) }
    let(:target) { create(:planting, owner:) }

    it 'saves a mention of an owned planting' do
      expect(job.save).to be true
    end

    context 'with a planting in a collaborated garden' do
      let(:garden) { create(:garden) }
      let(:target) { create(:planting, garden:, owner: garden.owner) }

      before { create(:garden_collaborator, garden:, member: owner) }

      it 'saves a mention of the shared planting' do
        expect(job.save).to be true
      end

      it 'allows editing a job mentioning the shared planting' do
        job.save!
        expect(job.reload.update(name: 'Updated task')).to be true
      end
    end

    context 'with a collaborator planting in an owned garden' do
      let(:garden) { create(:garden, owner:) }
      let(:collaborator) { create(:member) }
      let(:target) { create(:planting, garden:, owner: collaborator) }

      before { create(:garden_collaborator, garden:, member: collaborator) }

      it 'saves a mention of the shared planting' do
        expect(job.save).to be true
      end
    end

    context 'with an unrelated planting' do
      let(:target) { create(:planting) }

      it { is_expected.not_to be_valid }
    end

    context 'with an unrelated garden' do
      let(:target) { create(:garden) }

      it { is_expected.not_to be_valid }
    end

    context 'with another member\'s seeds' do
      let(:target) { create(:seed) }

      it { is_expected.not_to be_valid }
    end

    context 'with a crop' do
      let(:target) { create(:crop) }

      it { is_expected.to be_valid }
    end

    context 'with a missing planting' do
      before { target.destroy! }

      it { is_expected.not_to be_valid }
    end

    shared_examples 'an editable job after a mentioned target is deleted' do
      before do
        job.save!
        target.destroy!
        job.reload
      end

      it 'allows renaming the job' do
        expect(job.update(name: 'Updated task')).to be true
      end

      it 'allows finishing the job' do
        expect(job.update(finished: true)).to be true
      end

      it 'allows adding an available mention alongside the deleted reference' do
        crop = create(:crop)
        expect(job.update(mentions: job.mentions + [{ 'type' => 'Crop', 'id' => crop.id }])).to be true
      end

      it 'rejects a new unavailable mention' do
        unrelated = create(:planting)
        expect(job.update(mentions: job.mentions + [{ 'type' => 'Planting', 'id' => unrelated.id }])).to be false
      end
    end

    context 'when a saved planting mention is deleted' do
      it_behaves_like 'an editable job after a mentioned target is deleted'
    end

    context 'when a saved seed mention is deleted' do
      let(:target) { create(:seed, owner:) }

      it_behaves_like 'an editable job after a mentioned target is deleted'
    end
  end

  describe '#planting_id=' do
    subject(:job) { build(:job, jobbable:) }

    let(:jobbable) { create(:crop) }
    let(:planting) { create(:planting) }

    context 'with a planting\'s id' do
      before { job.planting_id = planting.id }

      it 'makes the job about that planting' do
        expect(job.jobbable).to eq planting
      end
    end

    context 'with no id, as when the form chooses no planting' do
      before { job.planting_id = '' }

      it 'leaves a job about a crop alone' do
        expect(job.jobbable).to eq jobbable
      end
    end
  end

  describe 'syncing edited links with mentions' do
    let(:owner) { create(:member) }
    let(:garden) { create(:garden, owner:) }
    let(:planting) { create(:planting, owner:, garden:) }
    let(:replacement) { create(:planting, owner:, garden:) }
    let(:crop) { create(:crop) }
    let(:crop_reference) { { 'type' => 'Crop', 'id' => crop.id } }
    let(:job) do
      create(:job, owner:, garden:, jobbable: planting, mentions: [
               { 'type' => 'Garden', 'id' => garden.id },
               { 'type' => 'Planting', 'id' => planting.id }, crop_reference
             ])
    end

    it 'replaces the planting mention and preserves other mentions' do
      job.update!(planting_id: replacement.id)

      expect(job.reload.mention_targets).to contain_exactly(garden, replacement, crop)
    end

    it 'replaces the garden mention and preserves other mentions' do
      other_garden = create(:garden, owner:)
      job.update!(garden_id: other_garden.id)

      expect(job.reload.mention_targets).to contain_exactly(other_garden, planting, crop)
    end

    it 'removes a cleared link from mentions' do
      job.update!(jobbable: nil)

      expect(job.reload.mention_targets).to contain_exactly(garden, crop)
    end

    it 'keeps explicitly edited mentions authoritative' do
      job.update!(planting_id: replacement.id, mentions: [crop_reference])

      expect(job.reload.mention_targets).to eq [crop]
    end
  end

  describe '#finished_at' do
    let(:job) { create(:job, finished: false) }

    it 'is set when the job is crossed off' do
      job.update!(finished: true)
      expect(job.finished_at).to be_within(1.minute).of(Time.zone.now)
    end

    it 'is cleared when the job is put back' do
      job.update!(finished: true)
      job.update!(finished: false)
      expect(job.finished_at).to be_nil
    end

    it 'is left alone when something else changes' do
      job.update!(finished: true)
      expect { job.update!(name: 'Another name') }.not_to(change { job.reload.finished_at })
    end
  end

  describe 'setting garden from planting' do
    let(:owner) { create(:member) }
    let(:garden) { create(:garden, owner:) }
    let(:planting) { create(:planting, garden:, owner:) }
    let(:job) { build(:job, owner:, jobbable: planting, garden: nil) }

    it 'sets the garden from the planting' do
      job.validate
      expect(job.garden).to eq garden
    end
  end

  describe '.for_member' do
    subject(:jobs) { described_class.for_member(owner) }

    let(:owner) { create(:member) }
    let(:collaborated_garden) { create(:garden) }
    let!(:own_job) { create(:job, owner:) }
    let!(:garden_job) { create(:job, garden: collaborated_garden) }
    let!(:other_job) { create(:job) }

    before do
      create(:garden_collaborator, garden: collaborated_garden, member: owner)
    end

    it 'includes own jobs' do
      expect(jobs).to include(own_job)
    end

    it 'includes jobs for gardens where member is collaborator' do
      expect(jobs).to include(garden_job)
    end

    it 'leaves out jobs from unrelated members' do
      expect(jobs).not_to include(other_job)
    end
  end

  describe 'finding jobs through mentions' do
    let(:owner) { create(:member) }
    let(:first_garden) { create(:garden, owner:) }
    let(:second_garden) { create(:garden, owner:) }
    let(:collaborator) { create(:member) }
    let(:unrelated_member) { create(:member) }
    let(:targets) { [first_garden, second_garden] }
    let(:job) do
      create(:job, owner:, garden: first_garden,
                   mentions: targets.map { |target| { 'type' => target.class.name, 'id' => target.id } })
    end

    before { create(:garden_collaborator, garden: second_garden, member: collaborator) }

    shared_examples 'jobs related through every mention' do
      it 'includes the job in the second garden' do
        expect(described_class.for_garden(second_garden)).to include(job)
      end

      it 'includes the job for the second garden’s collaborator' do
        expect(described_class.for_member(collaborator)).to include(job)
      end

      it 'does not duplicate a job related through multiple links' do
        job
        expect(described_class.for_garden(first_garden).where(id: job.id).count).to eq 1
      end

      it 'leaves the job out of unrelated members’ lists' do
        expect(described_class.for_member(unrelated_member)).not_to include(job)
      end
    end

    context 'with mentions of two gardens' do
      it_behaves_like 'jobs related through every mention'
    end

    context 'with mentions of plantings in two gardens' do
      let(:targets) { [first_garden, second_garden].map { |garden| create(:planting, owner:, garden:) } }

      it_behaves_like 'jobs related through every mention'
    end
  end

  describe '.finished_this_week' do
    subject(:finished) { described_class.finished_this_week }

    it 'has the jobs crossed off since the week began' do
      expect(finished).to include(create(:job, finished: true))
    end

    it 'leaves out jobs crossed off earlier' do
      earlier = travel_to(2.weeks.ago) { create(:job, finished: true) }
      expect(finished).not_to include(earlier)
    end

    it 'leaves out jobs not crossed off' do
      expect(finished).not_to include(create(:job, finished: false))
    end
  end
end
