# frozen_string_literal: true

require 'rails_helper'

describe DomesticatedAnimals::EggsController, flipper: :domesticated_animals do
  let(:owner) { create(:member) }
  let(:animal) { create(:domesticated_animal, owner:, category: 'chicken', lays_eggs: true) }
  let(:attributes) { { laid_on: '2026-11-01', quantity: '2' } }

  describe 'POST create' do
    subject(:request) { post domesticated_animal_eggs_path(animal), params: { animal_egg: attributes } }

    context 'when signed in as the owner' do
      before { sign_in owner }

      it 'records the eggs' do
        expect { request }.to change(animal.eggs, :count).by(1)
      end

      it 'returns to the eggs section of the animal' do
        request
        expect(response).to redirect_to domesticated_animal_path(animal, anchor: 'eggs')
      end

      it 'replaces a record for the same day' do
        create(:animal_egg, domesticated_animal: animal, laid_on: Date.new(2026, 11, 1), quantity: 9)
        expect { request }.not_to change(animal.eggs, :count)
      end

      it 'keeps the corrected number for that day' do
        create(:animal_egg, domesticated_animal: animal, laid_on: Date.new(2026, 11, 1), quantity: 9)
        request
        expect(animal.eggs.first.quantity).to eq 2
      end

      context 'when the animal is not marked as laying eggs' do
        let(:animal) { create(:domesticated_animal, owner:, category: 'chicken', lays_eggs: false) }

        it 'does not record the eggs' do
          expect { request }.not_to change(AnimalEgg, :count)
        end
      end

      context 'with a date in the future' do
        let(:attributes) { super().merge(laid_on: 2.days.from_now.to_date.iso8601) }

        it 'does not record it' do
          expect { request }.not_to change(AnimalEgg, :count)
        end

        it 'says why' do
          request
          expect(flash[:alert]).to include 'in the future'
        end
      end
    end

    context 'when signed in as someone else' do
      before { sign_in create(:member) }

      it 'does not record the eggs' do
        expect { request }.not_to change(AnimalEgg, :count)
      end
    end

    context 'when not signed in' do
      it 'does not record the eggs' do
        expect { request }.not_to change(AnimalEgg, :count)
      end
    end
  end

  describe 'DELETE destroy' do
    subject(:request) { delete domesticated_animal_egg_path(animal, egg) }

    let!(:egg) { create(:animal_egg, domesticated_animal: animal) }

    context 'when signed in as the owner' do
      before { sign_in owner }

      it 'removes the record' do
        expect { request }.to change(AnimalEgg, :count).by(-1)
      end
    end

    context 'when signed in as someone else' do
      before { sign_in create(:member) }

      it 'keeps the record' do
        expect { request }.not_to change(AnimalEgg, :count)
      end
    end
  end

  context 'when the feature is off' do
    before do
      Flipper.disable(:domesticated_animals)
      sign_in owner
    end

    it 'does not record eggs' do
      post domesticated_animal_eggs_path(animal), params: { animal_egg: attributes }
      expect(response).to have_http_status(:not_found)
    end
  end
end
