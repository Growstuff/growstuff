# frozen_string_literal: true

require 'rails_helper'

describe SeedSuggestions do
  subject(:suggestions) { described_class.new(seed) }

  let(:facts) { { 'brand' => 'D.T. Brown', 'germination_days_min' => 10, 'germination_days_max' => 14 } }
  let(:seed) { create(:seed, variety: 'Red Ace', brand: nil, suggestions: { 'facts' => facts, 'by' => 'a-model' }) }

  describe '.clean' do
    subject(:clean) { described_class.clean({ facts:, by: 'a-model' }, create(:seed)) }

    let(:facts) do
      { brand: 'D.T. Brown', sow_months: [9, 10], plant_before_year: 2029, row_spacing: 'wide', organic: 'very',
        gmo: 'unknown', variety: '', quantity: -5, owner_id: 1 }
    end

    it('keeps only facts a seed can have') do
      expect(clean['facts']).to eq('brand' => 'D.T. Brown', 'sow_months' => [9, 10], 'plant_before_year' => 2029)
    end

    it('keeps who read them') { expect(clean['by']).to eq 'a-model' }
    it('is not complete unless it says so') { expect(clean['facts_complete']).to be false }

    it 'keeps that it is complete' do
      expect(described_class.clean({ facts:, facts_complete: true }, create(:seed))['facts_complete']).to be true
    end

    it('has no comment when none was given') { expect(clean['comment']).to eq '' }

    context 'with a long comment' do
      subject(:clean) { described_class.clean({ facts:, comment: 'word ' * 200 }, create(:seed)) }

      it('shortens it') { expect(clean['comment'].length).to be <= described_class::COMMENT_LENGTH }
    end

    context 'with months that are not months' do
      let(:facts) { { sow_months: [13] } }

      it('drops them') { expect(clean['facts']).to be_empty }
    end

    context 'with facts that are not a list of facts' do
      let(:facts) { 'nonsense' }

      it('has none') { expect(clean['facts']).to be_empty }
    end
  end

  describe '.waiting_for' do
    subject(:waiting) { described_class.waiting_for(seed.owner).map(&:seed) }

    before do
      create(:seed, suggestions: { 'facts' => facts })
      create(:seed, owner: seed.owner)
      create(:seed, owner: seed.owner, brand: 'D.T. Brown', suggestions: { 'facts' => { 'brand' => 'D.T. Brown' } })
    end

    it('has only their own seeds with something to answer') { expect(waiting).to eq [seed] }
  end

  describe '#groups' do
    it('asks about a range once') { expect(suggestions.groups).to eq %w(brand germination) }

    context 'when the seed says the same already' do
      let(:facts) { { 'variety' => 'Red Ace' } }

      it('has nothing to ask') { expect(suggestions).not_to be_any }
    end
  end

  describe '#location_for' do
    let(:seed) { create(:seed, suggestions: { 'facts' => { 'sow_months' => [9] }, 'location' => 'Wellington, New Zealand' }) }

    it('is where the months to sow are for') { expect(suggestions.location_for('sow_months')).to eq 'Wellington' }
    it('is nothing for facts that are the same everywhere') { expect(suggestions.location_for('brand')).to be_nil }
  end

  describe '#jobs' do
    let(:job) { { 'type' => 'thin', 'name' => 'Thin the seedlings' } }
    let(:seed) { create(:seed, brand: nil, suggestions: { 'facts' => facts, 'jobs' => [job] }) }

    it('has what the packet says to do') { expect(suggestions.jobs.map(&:name)).to eq ['Thin the seedlings'] }

    it 'still has them once the facts are dismissed' do
      suggestions.dismiss
      expect(described_class.new(seed.reload).jobs.size).to eq 1
    end

    it 'has none for a packet read without looking for them' do
      expect(described_class.new(build(:seed, suggestions: { 'facts' => {} })).jobs).to be_empty
    end
  end

  describe '#replaces?' do
    let(:facts) { { 'variety' => 'Detroit Red Globe', 'brand' => 'D.T. Brown' } }

    it('is not so when the seed has nothing there') { expect(suggestions.replaces?('brand')).to be false }
    it('is so when the seed has something else') { expect(suggestions.replaces?('variety')).to be true }
  end

  describe '#accept' do
    let(:chosen) { %w(germination) }

    before { suggestions.accept(chosen) }

    it('saves what was chosen') { expect(seed.reload).to have_attributes(germination_days_min: 10, germination_days_max: 14) }
    it('leaves out the rest') { expect(seed.reload.brand).to be_nil }
    it('is not waiting any more') { expect(described_class.new(seed.reload)).not_to be_waiting }
    it('is not listed') { expect(described_class.waiting_for(seed.owner)).to be_empty }
    it('remembers the rest') { expect(described_class.new(seed.reload)).to be_dismissed }
    it('does not wait to be read again') { expect(Seed.awaiting_suggestions).not_to include(seed) }

    context 'with all of them' do
      let(:chosen) { %w(brand germination) }

      it('leaves nothing to bring back') { expect(described_class.new(seed.reload)).not_to be_dismissed }
    end

    context 'with one end of a range, on a seed that has both' do
      let(:facts) { { 'germination_days_min' => 7 } }
      let(:seed) { create(:seed, germination_days_min: 10, germination_days_max: 14, suggestions: { 'facts' => facts }) }

      it('replaces the whole range') { expect(seed.reload).to have_attributes(germination_days_min: 7, germination_days_max: nil) }
    end

    context 'with something that was not suggested' do
      let(:chosen) { %w(variety owner_id) }

      it('changes nothing') { expect(seed.reload.variety).to eq 'Red Ace' }
    end
  end

  describe 'notes' do
    let(:facts) { { 'description' => 'Full sun.' } }
    let(:seed) { create(:seed, description: 'From Nan.', suggestions: { 'facts' => facts }) }

    it('replace nothing') { expect(suggestions.replaces?('notes')).to be false }

    it('go after what the owner wrote') do
      suggestions.accept(%w(notes))
      expect(seed.reload.description).to eq "From Nan.\n\nFull sun."
    end

    it('are not asked about once they are there') do
      suggestions.accept(%w(notes))
      expect(described_class.new(seed.reload)).not_to be_any
    end

    it('are left as they were when not chosen') do
      suggestions.dismiss
      expect(seed.reload.description).to eq 'From Nan.'
    end
  end

  describe '#bring_back' do
    before do
      suggestions.accept(%w(germination))
      suggestions.bring_back
    end

    it('asks about what was dismissed') { expect(described_class.new(seed.reload).groups).to eq %w(brand) }
    it('is waiting again') { expect(described_class.waiting_for(seed.owner).map(&:seed)).to eq [seed] }
  end

  describe '#notify' do
    let!(:cropbot) { Member.find_by(login_name: 'cropbot') || create(:member, login_name: 'cropbot') }

    before { suggestions.notify }

    it('tells the owner') { expect(seed.owner.notifications.count).to eq 1 }
    it('is about them, not the one seed') { expect(seed.owner.notifications.first.event.record).to eq seed.owner }
    it('is from CropBot') { expect(seed.owner.notifications.first.actor).to eq cropbot }

    context 'when another of their packets is read' do
      let(:another) { create(:seed, owner: seed.owner, brand: nil, suggestions: { 'facts' => facts }) }

      it('does not tell them again') { expect { described_class.new(another).notify }.not_to(change { seed.owner.notifications.count }) }

      it('tells them again once they have read the last one') do
        seed.owner.notifications.mark_as_read
        expect { described_class.new(another).notify }.to change { seed.owner.notifications.count }.by(1)
      end
    end

    context 'when there is nothing to suggest' do
      let(:facts) { {} }

      it('says nothing') { expect(seed.owner.notifications.count).to eq 0 }
    end
  end

  it('is left out of the public JSON') { expect(seed.as_json).not_to have_key('suggestions') }
end
