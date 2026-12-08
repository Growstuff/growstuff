# frozen_string_literal: true

require 'rails_helper'

describe DomesticatedAnimal do
  subject(:animal) { build(:domesticated_animal) }

  it 'is valid with the required details' do
    expect(animal).to be_valid
  end

  %i(name species category owner).each do |field|
    it "requires #{field}" do
      animal.public_send("#{field}=", nil)
      expect(animal).not_to be_valid
    end
  end

  describe 'meat and dairy' do
    it 'is not a meat animal by default' do
      expect(animal).not_to be_meat_animal
    end

    it 'is not a dairy animal by default' do
      expect(animal).not_to be_dairy_animal
    end

    %w(goat cattle sheep).each do |category|
      it "can be a dairy animal when it is #{category}" do
        animal.assign_attributes(category:, dairy_animal: true)
        animal.valid?
        expect(animal).to be_dairy_animal
      end
    end

    it 'is not a dairy animal when it is another kind' do
      animal.assign_attributes(category: 'chicken', dairy_animal: true)
      animal.valid?
      expect(animal).not_to be_dairy_animal
    end

    %w(chicken pig cattle rabbit goat).each do |category|
      it "can be a meat animal when it is #{category}" do
        animal.assign_attributes(category:, meat_animal: true)
        animal.valid?
        expect(animal).to be_meat_animal
      end
    end

    %w(sheep alpaca llama goat rabbit).each do |category|
      it "can be a fibre animal when it is #{category}" do
        animal.assign_attributes(category:, fibre_animal: true)
        animal.valid?
        expect(animal).to be_fibre_animal
      end
    end

    %w(chicken duck quail).each do |category|
      it "can lay eggs when it is #{category}" do
        animal.assign_attributes(category:, lays_eggs: true)
        animal.valid?
        expect(animal).to be_lays_eggs
      end
    end

    %w(dog sheep rabbit).each do |category|
      it "does not lay eggs when it is #{category}" do
        animal.assign_attributes(category:, lays_eggs: true)
        animal.valid?
        expect(animal).not_to be_lays_eggs
      end
    end

    %w(cattle chicken dog).each do |category|
      it "is not a fibre animal when it is #{category}" do
        animal.assign_attributes(category:, fibre_animal: true)
        animal.valid?
        expect(animal).not_to be_fibre_animal
      end
    end

    %w(dog cat).each do |category|
      it "is not a meat animal when it is #{category}" do
        animal.assign_attributes(category:, meat_animal: true)
        animal.valid?
        expect(animal).not_to be_meat_animal
      end
    end
  end

  describe 'GROUPS' do
    it 'put every category in a group' do
      expect(described_class::GROUPS.values.flatten).to match_array described_class.categories.keys
    end
  end

  describe '#group' do
    it 'lists a chicken with the birds' do
      animal.category = 'chicken'
      expect(animal.group).to eq 'birds'
    end

    it 'lists a rabbit with the companion animals' do
      animal.category = 'rabbit'
      expect(animal.group).to eq 'companion_and_working_animals'
    end

    it 'lists a rabbit kept for meat with the farm animals' do
      animal.assign_attributes(category: 'rabbit', meat_animal: true)
      expect(animal.group).to eq 'farm_animals'
    end

    %w(horse donkey).each do |category|
      it "lists a #{category} with the companion and working animals" do
        animal.category = category
        expect(animal.group).to eq 'companion_and_working_animals'
      end
    end

    it 'lists a horse kept for meat with the farm animals' do
      animal.assign_attributes(category: 'horse', meat_animal: true)
      expect(animal.group).to eq 'farm_animals'
    end

    it 'lists a chicken kept for meat with the birds' do
      animal.assign_attributes(category: 'chicken', meat_animal: true)
      expect(animal.group).to eq 'birds'
    end
  end

  it 'does not require what it is kept for' do
    animal.kept_for = nil
    expect(animal).to be_valid
  end

  it 'limits what it is kept for to 255 characters' do
    animal.kept_for = 'a' * 256
    expect(animal).not_to be_valid
  end

  it 'treats a blank kept for as nothing' do
    animal.kept_for = '  '
    expect(animal.kept_for).to be_nil
  end

  it 'does not require a breed' do
    animal.breed = nil
    expect(animal).to be_valid
  end

  it 'limits the breed to 255 characters' do
    animal.breed = 'a' * 256
    expect(animal).not_to be_valid
  end

  it 'rejects an unsupported category' do
    animal.category = 'dragon'
    expect(animal).not_to be_valid
  end

  %w(guinea_pig sheep horse goat duck goose pig cattle rabbit donkey alpaca llama quail guinea_fowl pigeon ferret other).each do |category|
    it "accepts the #{category} category" do
      animal.category = category
      expect(animal).to be_valid
    end
  end

  it 'allows an unspecified biological sex' do
    animal.biological_sex = ''
    expect(animal).to be_valid
  end

  described_class.alignments.each_key do |alignment|
    it "accepts the #{alignment} alignment" do
      animal.alignment = alignment
      expect(animal).to be_valid
    end
  end

  it 'allows an unrated alignment' do
    animal.alignment = ''
    expect(animal).to be_valid
  end

  it 'rejects an unsupported alignment' do
    animal.alignment = 'chaos_demon'
    expect(animal).not_to be_valid
  end

  it 'rejects an unsupported biological sex' do
    animal.biological_sex = 'invalid'
    expect(animal).not_to be_valid
  end

  it 'rejects death before birth' do
    animal.assign_attributes(date_of_birth: Date.new(2024, 5, 2), date_of_death: Date.new(2024, 5, 1))
    expect(animal).not_to be_valid
  end

  it 'accepts death on the birth date' do
    animal.assign_attributes(date_of_birth: Date.new(2024, 5, 2), date_of_death: Date.new(2024, 5, 2))
    expect(animal).to be_valid
  end

  context 'with a saved animal' do
    subject(:animal) { create(:domesticated_animal) }

    it 'links a photo belonging to its owner' do
      photo = create(:photo, owner: animal.owner)
      animal.photos << photo
      expect(photo.domesticated_animals).to contain_exactly(animal)
    end

    it 'rejects a photo belonging to someone else' do
      association = animal.photo_associations.build(photo: create(:photo))
      expect(association).not_to be_valid
    end

    it 'is hidden when its owner is discarded' do
      animal.owner.discard
      expect(described_class.find_by(id: animal.id)).to be_nil
    end

    it 'is destroyed with its owner' do
      id = animal.id
      animal.owner.destroy!
      expect(described_class.find_by(id:)).to be_nil
    end

    it 'keeps jobs when deleted', flipper: :domesticated_animals do
      job = create(:job, owner: animal.owner, jobbable: animal)
      animal.destroy!
      expect(job.reload.jobbable).to be_nil
    end
  end
end
