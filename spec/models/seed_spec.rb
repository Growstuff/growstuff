# frozen_string_literal: true

require 'rails_helper'

describe Seed do
  let(:owner) { create(:owner, login_name: 'tamateapokaiwhenua') }
  let(:seed)  { build(:seed, owner:) }

  it 'saves a basic seed' do
    expect(seed.save).to be(true)
  end

  it "has a slug" do
    seed.save
    expect(seed.slug).to match(/tamateapokaiwhenua-magic-bean/)
  end

  context 'quantity' do
    it 'allows integer quantities' do
      @seed = build(:seed, quantity: 99)
      expect(@seed).to be_valid
    end

    it "doesn't allow decimal quantities" do
      @seed = build(:seed, quantity: 99.9)
      expect(@seed).not_to be_valid
    end

    it "doesn't allow non-numeric quantities" do
      @seed = build(:seed, quantity: 'foo')
      expect(@seed).not_to be_valid
    end

    it "allows blank quantities" do
      @seed = build(:seed, quantity: nil)
      expect(@seed).to be_valid
      @seed = build(:seed, quantity: '')
      expect(@seed).to be_valid
    end
  end

  context 'tradable' do
    it 'all valid tradable_to values should work' do
      %w(nowhere locally nationally internationally).each do |t|
        @seed = build(:seed, tradable_to: t)
        expect(@seed).to be_valid
      end
    end

    it 'refuses invalid tradable_to values' do
      @seed = build(:seed, tradable_to: 'not valid')
      expect(@seed).not_to be_valid
      expect(@seed.errors[:tradable_to]).to include(
        "You may only trade seed nowhere, locally, " \
        "nationally, or internationally"
      )
    end

    it 'does not allow nil or blank values' do
      @seed = build(:seed, tradable_to: nil)
      expect(@seed).not_to be_valid
      @seed = build(:seed, tradable_to: '')
      expect(@seed).not_to be_valid
    end

    it 'tradable gives the right answers' do
      @seed = create(:seed, tradable_to: 'nowhere')
      expect(@seed.tradable).to be false
      @seed = create(:seed, tradable_to: 'locally')
      expect(@seed.tradable).to be true
      @seed = create(:seed, tradable_to: 'nationally')
      expect(@seed.tradable).to be true
      @seed = create(:seed, tradable_to: 'internationally')
      expect(@seed.tradable).to be true
    end

    it 'recognises a tradable seed' do
      expect(create(:tradable_seed).tradable).to be true
    end

    it 'recognises an untradable seed' do
      expect(create(:untradable_seed).tradable).to be false
    end

    it 'scopes correctly' do
      @tradable = create(:tradable_seed)
      @untradable = create(:untradable_seed)
      expect(described_class.tradable).to include @tradable
      expect(described_class.tradable).not_to include @untradable
    end
  end

  context 'organic, gmo, heirloom' do
    it 'all valid organic values should work' do
      ['certified organic', 'non-certified organic',
       'conventional/non-organic', 'unknown'].each do |t|
        @seed = build(:seed, organic: t)
        expect(@seed).to be_valid
      end
    end

    it 'all valid GMO values should work' do
      ['certified GMO-free', 'non-certified GMO-free',
       'GMO', 'unknown'].each do |t|
        @seed = build(:seed, gmo: t)
        expect(@seed).to be_valid
      end
    end

    it 'all valid heirloom values should work' do
      %w(heirloom hybrid unknown).each do |t|
        @seed = build(:seed, heirloom: t)
        expect(@seed).to be_valid
      end
    end

    it 'refuses invalid organic/GMO/heirloom values' do
      %i(organic gmo heirloom).each do |field|
        @seed = build(:seed, field => 'not valid')
        expect(@seed).not_to be_valid
        expect(@seed.errors[field]).not_to be_empty
      end
    end

    it 'does not allow nil or blank values' do
      %i(organic gmo heirloom).each do |field|
        @seed = build(:seed, field => nil)
        expect(@seed).not_to be_valid
        @seed = build(:seed, field => '')
        expect(@seed).not_to be_valid
      end
    end
  end

  describe 'plant_before_year' do
    let(:seed) { create(:seed) }

    it 'reads back the year of the stored date' do
      seed.update!(plant_before: Date.new(2027, 3, 4))
      expect(seed.plant_before_year).to eq 2027
    end

    it 'stores a given year as the last day of it' do
      seed.update!(plant_before_year: '2027')
      expect(seed.plant_before).to eq Date.new(2027, 12, 31)
    end

    it 'clears the date when given nothing' do
      seed.update!(plant_before_year: '')
      expect(seed.plant_before).to be_nil
    end

    it 'refuses something that is not a year' do
      seed.plant_before_year = 'next spring'
      expect(seed).not_to be_valid
      expect(seed.errors[:plant_before_year]).to be_present
    end

    it 'reads back what was typed when it was not a year, to correct' do
      seed.plant_before_year = 'next spring'
      expect(seed.plant_before_year).to eq 'next spring'
    end

    it 'refuses a year outside the sensible range' do
      seed.plant_before_year = '1234'
      expect(seed).not_to be_valid
    end
  end

  context 'expired' do
    it 'returns seeds with a plant_before date in the past' do
      expired_seed = create(:seed, plant_before: 1.day.ago)
      not_expired_seed = create(:seed, plant_before: 1.day.from_now)
      expect(described_class.expired).to include expired_seed
      expect(described_class.expired).not_to include not_expired_seed
    end

    it 'does not return finished seeds' do
      expired_seed = create(:seed, plant_before: 1.day.ago, finished: true)
      expect(described_class.expired).not_to include expired_seed
    end
  end

  context 'photos' do
    let(:seed) { create(:seed) }

    before { seed.photos << create(:photo, owner: seed.owner) }

    it 'is found in has_photos scope' do
      expect(described_class.has_photos).to include(seed)
    end
  end

  context 'ancestry' do
    let(:parent_planting) { create(:planting) }
    let(:seed)            { create(:seed, parent_planting:, owner: parent_planting.owner) }

    it "seed has a parent planting" do
      expect(seed.parent_planting).to eq(parent_planting)
    end

    it "planting has a child seed" do
      expect(parent_planting.child_seeds).to eq [seed]
    end
  end

  context "finished" do
    describe 'has finished fields' do
      let(:seed) { create(:finished_seed) }

      it { expect(seed.finished).to be true }
      it { expect(seed.finished_at).to be_an_instance_of Date }
    end

    describe 'scopes' do
      let!(:seed)          { create(:seed)          }
      let!(:finished_seed) { create(:finished_seed) }

      describe 'has finished scope' do
        it { expect(described_class.finished).to include finished_seed }
        it { expect(described_class.finished).not_to include seed }
      end

      describe 'has current scope' do
        it { expect(described_class.current).to include seed }
        it { expect(described_class.current).not_to include finished_seed }
      end
    end
  end

  describe 'homepage' do
    subject { described_class.homepage_records(100) }

    let!(:tradable_seed) { create(:tradable_seed, finished: false)  }
    let!(:finished_seed)   { create(:tradable_seed, finished: true) }
    let!(:untradable_seed) { create(:untradable_seed)               }

    it { expect(subject.count).to eq 1 }
    it { expect(subject.first.id).to eq tradable_seed.id }
  end

  describe '.of_crop' do
    let(:tomato) { create(:crop, name: 'tomato') }
    let(:brandywine) { create(:crop, name: 'Brandywine tomato', parent: tomato) }
    let!(:variety_seed) { create(:seed, crop: brandywine) }
    let!(:parent_seed) { create(:seed, crop: tomato) }

    before { create(:seed, crop: create(:crop, name: 'cabbage')) }

    it { expect(described_class.of_crop(tomato)).to contain_exactly(variety_seed, parent_seed) }
    it { expect(described_class.of_crop(brandywine)).to contain_exactly(variety_seed) }
  end

  describe '.from_source' do
    let!(:own) { create(:seed, source: 'my own seed saving') }
    let!(:catalogue) { create(:seed, source: 'seed catalogue') }
    let!(:retail) { create(:seed, source: 'retail outlet') }
    let!(:bank) { create(:seed, source: 'seed bank or similar institution') }
    let!(:traded) { create(:seed, source: 'traded from another person') }

    it { expect(described_class.from_source('own')).to contain_exactly(own) }
    it { expect(described_class.from_source('catalogue')).to contain_exactly(catalogue) }
    it { expect(described_class.from_source('retail')).to contain_exactly(retail) }
    it { expect(described_class.from_source('bank')).to contain_exactly(bank) }
    it { expect(described_class.from_source('traded')).to contain_exactly(traded) }
    it { expect { described_class.from_source('gifted') }.to raise_error(KeyError) }
  end

  describe '.planted and .not_planted' do
    let!(:planted_seed) { create(:seed) }
    let!(:unplanted_seed) { create(:seed) }

    before { create_list(:planting, 2, parent_seed: planted_seed) }

    it { expect(described_class.planted).to contain_exactly(planted_seed) }
    it { expect(described_class.not_planted).to contain_exactly(unplanted_seed) }

    # Plantings have finished columns too, so the join must not make them ambiguous.
    it { expect(described_class.not_planted.active).to contain_exactly(unplanted_seed) }
    it { expect(described_class.not_planted.current.finished).to be_empty }
    it { expect(described_class.not_planted.expired).to contain_exactly(unplanted_seed) }
  end

  describe '#past_sow_by?' do
    it { expect(build(:seed, plant_before: Date.new(2020, 12, 31))).to be_past_sow_by }
    it { expect(build(:seed, plant_before: 1.year.from_now.to_date)).not_to be_past_sow_by }
    it { expect(build(:seed, plant_before: nil)).not_to be_past_sow_by }
  end

  describe '#heirloom_kind' do
    it { expect(build(:seed, heirloom: 'heirloom').heirloom_kind).to eq 'heirloom' }
    it { expect(build(:seed, heirloom: 'hybrid').heirloom_kind).to eq 'hybrid' }
    it { expect(build(:seed, heirloom: 'unknown').heirloom_kind).to be_nil }
  end

  describe '.sow_now_months' do
    it 'is this month early in it' do
      expect(described_class.sow_now_months(Date.new(2026, 11, 4))).to eq [11]
    end

    it 'includes next month near the end of this one' do
      expect(described_class.sow_now_months(Date.new(2026, 11, 25))).to eq [11, 12]
    end

    it 'goes on into January from December' do
      expect(described_class.sow_now_months(Date.new(2026, 12, 28))).to eq [12, 1]
    end
  end

  describe '.sown_in' do
    let!(:september) { create(:seed, sow_months: [9, 10]) }

    before { create(:seed, sow_months: [3]) }

    it { expect(described_class.sown_in(10)).to contain_exactly(september) }
    it { expect(described_class.sown_in([8, 9])).to contain_exactly(september) }
    it { expect(described_class.sown_in([])).to be_empty }
  end

  describe '.awaiting_suggestions' do
    subject(:awaiting) { described_class.awaiting_suggestions }

    let(:seed) { create(:seed, suggestions:) }
    let(:suggestions) { { 'facts' => {}, 'facts_complete' => false, 'at' => 2.days.ago.iso8601 } }

    def add_photo(label, at)
      seed.photo_associations.create!(photo: create(:photo, owner: seed.owner), label:, created_at: at, updated_at: at)
    end

    before { add_photo('front', 3.days.ago) }

    context 'when the packet has not been read' do
      let(:suggestions) { nil }

      it('has the seed') { expect(awaiting).to include(seed) }
    end

    context 'when it was partly read' do
      it('does not have the seed') { expect(awaiting).not_to include(seed) }

      it 'has the seed again once the other side is added' do
        add_photo('back', 1.day.ago)
        expect(awaiting).to include(seed)
      end

      it 'does not mind a photo that is not of the packet' do
        add_photo(nil, 1.day.ago)
        expect(awaiting).not_to include(seed)
      end

      it 'has the seed again once a photo is labelled as the packet' do
        photo = add_photo(nil, 3.days.ago)
        photo.update!(label: 'back')
        expect(awaiting).to include(seed)
      end
    end

    context 'when it was fully read' do
      let(:suggestions) { { 'facts' => {}, 'facts_complete' => true, 'at' => 2.days.ago.iso8601 } }

      it 'does not have the seed again when a photo is added' do
        add_photo('back', 1.day.ago)
        expect(awaiting).not_to include(seed)
      end
    end
  end

  describe '#bought_from_retail?' do
    it { expect(build(:seed, source: 'retail outlet')).to be_bought_from_retail }
    it { expect(build(:seed, source: 'my own seed saving')).not_to be_bought_from_retail }
    it { expect(build(:seed, source: 'seed catalogue')).not_to be_bought_from_retail }
  end

  context 'brand and barcode' do
    it 'allows valid brand and barcode' do
      seed = build(:seed, brand: 'Yates', barcode: '9310428001017')
      expect(seed).to be_valid
    end

    it 'refuses brand that is too long' do
      seed = build(:seed, brand: 'a' * 101)
      expect(seed).not_to be_valid
      expect(seed.errors[:brand]).to be_present
    end

    it 'refuses barcode that is too long' do
      seed = build(:seed, barcode: '1' * 101)
      expect(seed).not_to be_valid
      expect(seed.errors[:barcode]).to be_present
    end
  end
end
