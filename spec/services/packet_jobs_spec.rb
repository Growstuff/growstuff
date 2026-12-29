# frozen_string_literal: true

require 'rails_helper'

describe PacketJobs do
  subject(:packet_jobs) { described_class.new(planting, today:) }

  let(:today) { Date.new(2026, 10, 20) }
  let(:job) { { 'type' => 'thin', 'name' => 'Thin to 15 cm apart', 'words' => 'Thin out to 15cm.', 'days_after_sowing' => days } }
  let(:days) { nil }
  let(:seed) { create(:seed, suggestions: { 'facts' => {}, 'jobs' => [job] }) }
  let(:planting) do
    create(:planting, owner: seed.owner, garden: create(:garden, owner: seed.owner), crop: seed.crop, parent_seed: seed,
                      planted_from: 'seed', planted_at: Date.new(2026, 10, 20))
  end
  let(:offer) { packet_jobs.offers.first }

  # The crop's own thinning job, three weeks after sowing.
  shared_context 'with the same job in the crop template' do
    let(:anchor) { 'sowing' }
    let!(:step) do
      template = create(:crop_job_template, crop: seed.crop, status: 'published')
      create(:crop_job_step, crop_job_template: template, name: 'Thin the seedlings', offset_amount: 3, offset_unit: 'weeks', anchor:)
    end
  end

  describe '#offers' do
    context 'when the packet says when' do
      let(:days) { 14 }

      it('is due then') { expect(offer.due_date).to eq Date.new(2026, 11, 3) }
      it('is not an estimate') { expect(offer).not_to be_estimated }

      context 'with the same job in the crop template' do
        include_context 'with the same job in the crop template'

        it('goes by the packet') { expect(offer.due_date).to eq Date.new(2026, 11, 3) }
      end

      context 'when that day has gone by' do
        let(:today) { Date.new(2026, 11, 4) }

        it('is left out') { expect(packet_jobs).not_to be_any }
      end
    end

    context 'when neither the packet nor a template says when' do
      it('has no date') { expect(offer.due_date).to be_nil }
      it('is not an estimate') { expect(offer).not_to be_estimated }
    end

    context 'when only the crop template says when' do
      include_context 'with the same job in the crop template'

      it('borrows the date') { expect(offer.due_date).to eq Date.new(2026, 11, 10) }
      it('is an estimate') { expect(offer).to be_estimated }

      context 'when that counts from planting out' do
        let(:anchor) { 'planting_out' }

        it('has no date') { expect(offer.due_date).to be_nil }
      end

      context 'when the planting has that job already' do
        before { create(:job, owner: seed.owner, jobbable: planting, crop_job_step: step) }

        it('is left out') { expect(packet_jobs).not_to be_any }
      end
    end

    context 'when the planting was not sown from the seed' do
      before { planting.update!(parent_seed: nil) }

      it('has none') { expect(packet_jobs).not_to be_any }
    end

    context 'when the seed is someone else\'s' do
      before do
        planting
        seed.update!(owner: create(:member))
      end

      it('has none') { expect(described_class.new(planting.reload, today:)).not_to be_any }
    end

    context 'when the planting is finished' do
      before { planting.update!(finished: true) }

      it('has none') { expect(packet_jobs).not_to be_any }
    end

    context 'when it is part of a sowing that was moved' do
      before { planting.update!(source_planting: create(:planting, owner: seed.owner)) }

      it('has none') { expect(packet_jobs).not_to be_any }
    end
  end

  describe '#add' do
    subject(:added) { packet_jobs.add([job['name']]).first }

    it('is the grower\'s') { expect(added.owner).to eq seed.owner }
    it('is about the planting') { expect(added.jobbable).to eq planting }
    it('has what the packet says') { expect(added.description).to eq 'Thin out to 15cm.' }

    it 'makes only those chosen' do
      expect { packet_jobs.add(['Something else']) }.not_to change(Job, :count)
    end

    it 'does not ask again' do
      added
      expect(described_class.new(planting, today:)).not_to be_any
    end

    context 'with the same job in the crop template' do
      include_context 'with the same job in the crop template'

      it 'takes the place of the template\'s' do
        added
        expect(ApplyCropJobTemplate.new(step.crop_job_template, planting, today:).pending).to be_empty
      end
    end
  end

  describe '#dismiss' do
    before { packet_jobs.dismiss }

    it('does not ask again') { expect(described_class.new(planting, today:)).not_to be_any }

    it 'asks about another planting of the seed' do
      another = create(:planting, owner: seed.owner, garden: planting.garden, crop: seed.crop, parent_seed: seed, planted_at: today)
      expect(described_class.new(another, today:)).to be_any
    end
  end
end
