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

  describe '#groups' do
    it('asks about a range once') { expect(suggestions.groups).to eq %w(brand germination) }

    context 'when the seed says the same already' do
      let(:facts) { { 'variety' => 'Red Ace' } }

      it('has nothing to ask') { expect(suggestions).not_to be_any }
    end
  end

  describe '#fills_a_gap?' do
    let(:facts) { { 'variety' => 'Detroit Red Globe', 'brand' => 'D.T. Brown' } }

    it('is so when the seed has nothing there') { expect(suggestions.fills_a_gap?('brand')).to be true }
    it('is not so when it would replace something') { expect(suggestions.fills_a_gap?('variety')).to be false }
  end

  describe '#accept' do
    before { suggestions.accept(%w(germination)) }

    it('saves what was chosen') { expect(seed.reload).to have_attributes(germination_days_min: 10, germination_days_max: 14) }
    it('leaves out the rest') { expect(seed.reload.brand).to be_nil }
    it('has nothing more to ask') { expect(described_class.new(seed.reload)).not_to be_any }
    it('does not wait to be read again') { expect(Seed.awaiting_suggestions).not_to include(seed) }
  end

  describe '#accept with something that was not suggested' do
    before { suggestions.accept(%w(variety owner_id)) }

    it('changes nothing') { expect(seed.reload.variety).to eq 'Red Ace' }
  end

  describe '#notify' do
    let!(:cropbot) { Member.find_by(login_name: 'cropbot') || create(:member, login_name: 'cropbot') }

    before { suggestions.notify }

    it('tells the owner') { expect(seed.owner.notifications.count).to eq 1 }
    it('is from CropBot') { expect(seed.owner.notifications.first.actor).to eq cropbot }

    context 'when there is nothing to suggest' do
      let(:facts) { {} }

      it('says nothing') { expect(seed.owner.notifications.count).to eq 0 }
    end
  end

  it('is left out of the public JSON') { expect(seed.as_json).not_to have_key('suggestions') }
end
