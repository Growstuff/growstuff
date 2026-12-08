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
end
