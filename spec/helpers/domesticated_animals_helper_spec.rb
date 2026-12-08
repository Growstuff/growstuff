# frozen_string_literal: true

require 'rails_helper'

describe DomesticatedAnimalsHelper do
  describe '#animal_photo_url' do
    subject(:url) { helper.animal_photo_url(animal) }

    context 'without a photo' do
      let(:animal) { build(:domesticated_animal, category: 'goat') }

      it { is_expected.to match(%r{/assets/animals/goat.*\.svg}) }
    end

    context 'with a photo' do
      let(:animal) { create(:domesticated_animal) }
      let(:photo) { create(:photo, owner: animal.owner) }

      before { animal.photos << photo }

      it { is_expected.to eq photo.thumbnail_url }
    end
  end

  describe '#animal_uses' do
    subject(:uses) { helper.animal_uses(animal) }

    let(:animal) { build(:domesticated_animal, category: 'goat', meat_animal:, dairy_animal:) }
    let(:meat_animal) { false }
    let(:dairy_animal) { false }

    context 'when kept for neither' do
      it { is_expected.to be_blank }
    end

    context 'when kept for fibre' do
      let(:animal) { build(:domesticated_animal, category: 'sheep', fibre_animal: true) }

      it { is_expected.to eq I18n.t('domesticated_animals.uses.fibre').upcase_first }
    end

    context 'when kept for something in the owner\'s own words' do
      let(:animal) { build(:domesticated_animal, category: 'donkey', kept_for: 'pulling a cart') }

      it { is_expected.to eq 'Pulling a cart' }
    end

    context 'when kept for dairy and something else' do
      let(:animal) { build(:domesticated_animal, category: 'goat', dairy_animal: true, kept_for: 'clearing brambles') }

      it { is_expected.to eq "#{I18n.t('domesticated_animals.uses.dairy').upcase_first} and clearing brambles" }
    end

    context 'when kept to lay eggs' do
      let(:animal) { build(:domesticated_animal, category: 'chicken', lays_eggs: true) }

      it { is_expected.to eq I18n.t('domesticated_animals.uses.eggs').upcase_first }
    end

    context 'when kept for meat and dairy' do
      let(:meat_animal) { true }
      let(:dairy_animal) { true }

      it { is_expected.to include(I18n.t('domesticated_animals.uses.meat').upcase_first, I18n.t('domesticated_animals.uses.dairy')) }
    end
  end

  describe 'the drawings that stand in for photos' do
    DomesticatedAnimal.categories.each_key do |category|
      it "has one for #{category}" do
        expect { helper.image_path("animals/#{category}.svg") }.not_to raise_error
      end
    end
  end

  describe '#weight_series' do
    subject(:series) { helper.weight_series(animal) }

    let(:animal) { create(:domesticated_animal) }

    context 'without weights' do
      it { is_expected.to eq [nil, {}] }
    end

    context 'with weights in different units' do
      before do
        create(:animal_weight, domesticated_animal: animal, weighed_on: Date.new(2026, 11, 20), weight_quantity: 2.5, weight_unit: 'kg')
        create(:animal_weight, domesticated_animal: animal, weighed_on: Date.new(2026, 11, 2), weight_quantity: 2000, weight_unit: 'g')
      end

      it 'uses the unit of the latest weight' do
        expect(series.first).to eq 'kg'
      end

      it 'gives each day oldest first, in that unit' do
        expect(series.last).to eq('2026-11-02' => 2, '2026-11-20' => 2.5)
      end
    end
  end

  describe '#default_weight_unit' do
    subject(:unit) { helper.default_weight_unit(animal) }

    let(:animal) { create(:domesticated_animal) }

    context 'without weights' do
      it { is_expected.to eq 'kg' }
    end

    context 'with a weight in grams' do
      before { create(:animal_weight, domesticated_animal: animal, weight_unit: 'g', weight_quantity: 900) }

      it { is_expected.to eq 'g' }
    end
  end

  describe '#grouped_animals' do
    subject(:groups) { helper.grouped_animals(animals) }

    let(:animals) do
      [build(:domesticated_animal, name: 'Dot', category: 'dog'), build(:domesticated_animal, name: 'Clucky', category: 'chicken'),
       build(:domesticated_animal, name: 'Daisy', category: 'duck'), build(:domesticated_animal, name: 'Bok', category: 'chicken')]
    end

    it 'lists the groups that have animals, in order' do
      expect(groups.map(&:first)).to eq %w(birds companion_and_working_animals)
    end

    it 'keeps the animals of a kind together within a group, in the order given' do
      expect(groups.first.last.map(&:name)).to eq %w(Clucky Bok Daisy)
    end

    context 'with a rabbit kept for meat' do
      let(:animals) do
        [build(:domesticated_animal, name: 'Stew', category: 'rabbit', meat_animal: true), build(:domesticated_animal, category: 'dog')]
      end

      it 'lists it as a farm animal, not a companion animal' do
        expect(groups.to_h { |group, group_animals| [group, group_animals.map(&:category)] })
          .to eq('farm_animals' => %w(rabbit), 'companion_and_working_animals' => %w(dog))
      end
    end

    context 'without animals' do
      let(:animals) { [] }

      it { is_expected.to be_empty }
    end
  end

  describe '#show_eggs?' do
    subject { helper.show_eggs?(animal) }

    let(:animal) { create(:domesticated_animal, category: 'chicken', lays_eggs:) }
    let(:lays_eggs) { false }

    context 'when it does not lay eggs' do
      it { is_expected.to be false }
    end

    context 'when it lays eggs' do
      let(:lays_eggs) { true }

      it { is_expected.to be true }
    end

    context 'when it no longer lays eggs but has some recorded' do
      before { create(:animal_egg, domesticated_animal: animal) }

      it { is_expected.to be true }
    end
  end
end
