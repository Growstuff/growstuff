# frozen_string_literal: true

require 'rails_helper'

describe AnimalEgg do
  subject(:egg) { build(:animal_egg) }

  it 'is valid with the required details' do
    expect(egg).to be_valid
  end

  %i(domesticated_animal laid_on quantity).each do |field|
    it "requires #{field}" do
      egg.public_send("#{field}=", nil)
      expect(egg).not_to be_valid
    end
  end

  it 'must be at least one' do
    egg.quantity = 0
    expect(egg).not_to be_valid
  end

  it 'must be a whole number' do
    egg.quantity = 1.5
    expect(egg).not_to be_valid
  end

  it 'cannot be more than the most a day takes' do
    egg.quantity = described_class::MAX_QUANTITY + 1
    expect(egg).not_to be_valid
  end

  it 'cannot be laid in the future' do
    egg.laid_on = Date.tomorrow
    expect(egg).not_to be_valid
  end

  it 'is one record a day for an animal' do
    egg.save!
    expect(build(:animal_egg, domesticated_animal: egg.domesticated_animal, laid_on: egg.laid_on)).not_to be_valid
  end

  it 'goes when the animal does' do
    egg.save!
    expect { egg.domesticated_animal.destroy }.to change(described_class, :count).by(-1)
  end
end
