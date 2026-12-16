# frozen_string_literal: true

require 'rails_helper'

describe AnimalWeight do
  subject(:weight) { build(:animal_weight) }

  it 'is valid with the required details' do
    expect(weight).to be_valid
  end

  %i(domesticated_animal weighed_on weight_quantity weight_unit).each do |field|
    it "requires #{field}" do
      weight.public_send("#{field}=", nil)
      expect(weight).not_to be_valid
    end
  end

  it 'must be more than nothing' do
    weight.weight_quantity = 0
    expect(weight).not_to be_valid
  end

  it 'rejects a unit it does not know' do
    weight.weight_unit = 'stone'
    expect(weight).not_to be_valid
  end

  it 'cannot be in the future' do
    weight.weighed_on = Date.tomorrow
    expect(weight).not_to be_valid
  end

  it 'is one a day for an animal' do
    weight.save!
    expect(build(:animal_weight, domesticated_animal: weight.domesticated_animal, weighed_on: weight.weighed_on)).not_to be_valid
  end

  it 'can be on the same day as another animal\'s' do
    weight.save!
    expect(build(:animal_weight, weighed_on: weight.weighed_on)).to be_valid
  end

  describe 'in kilograms' do
    { 'kg' => 2.5, 'g' => 0.0025, 'lb' => 1.1340, 'oz' => 0.0709 }.each do |unit, expected|
      it "is worked out from #{unit}" do
        weight.assign_attributes(weight_unit: unit)
        weight.valid?
        expect(weight.si_weight.to_f).to be_within(0.0001).of(expected)
      end
    end
  end

  describe '#weight_in' do
    it 'gives the weight in another unit' do
      weight.assign_attributes(weight_quantity: 1, weight_unit: 'kg')
      weight.valid?
      expect(weight.weight_in('g')).to eq 1000
    end
  end

  describe 'with its animal' do
    let(:animal) { create(:domesticated_animal) }

    it 'goes when the animal does' do
      create(:animal_weight, domesticated_animal: animal)
      expect { animal.destroy }.to change(described_class, :count).by(-1)
    end

    it 'is listed oldest first' do
      later = create(:animal_weight, domesticated_animal: animal, weighed_on: Date.new(2026, 11, 20))
      earlier = create(:animal_weight, domesticated_animal: animal, weighed_on: Date.new(2026, 11, 2))
      expect(animal.weights.chronological).to eq [earlier, later]
    end
  end
end
