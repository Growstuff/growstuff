# frozen_string_literal: true

require 'rails_helper'

describe DomesticatedAnimals::WeightsController, flipper: :domesticated_animals do
  let(:owner) { create(:member) }
  let(:animal) { create(:domesticated_animal, owner:) }
  let(:attributes) { { weighed_on: '2026-11-01', weight_quantity: '3.2', weight_unit: 'kg' } }

  describe 'POST create' do
    subject(:request) { post domesticated_animal_weights_path(animal), params: { animal_weight: attributes } }

    context 'when signed in as the owner' do
      before { sign_in owner }

      it 'records the weight' do
        expect { request }.to change(animal.weights, :count).by(1)
      end

      it 'returns to the weight section of the animal' do
        request
        expect(response).to redirect_to domesticated_animal_path(animal, anchor: 'weight')
      end

      it 'replaces a weight for the same day' do
        create(:animal_weight, domesticated_animal: animal, weighed_on: Date.new(2026, 11, 1), weight_quantity: 9)
        expect { request }.not_to change(animal.weights, :count)
      end

      it 'keeps the corrected weight for that day' do
        create(:animal_weight, domesticated_animal: animal, weighed_on: Date.new(2026, 11, 1), weight_quantity: 9)
        request
        expect(animal.weights.first.weight_quantity).to eq 3.2
      end

      context 'with a date in the future' do
        let(:attributes) { super().merge(weighed_on: 2.days.from_now.to_date.iso8601) }

        it 'does not record it' do
          expect { request }.not_to change(AnimalWeight, :count)
        end

        it 'says why' do
          request
          expect(flash[:alert]).to include 'in the future'
        end
      end
    end

    context 'when signed in as someone else' do
      before { sign_in create(:member) }

      it 'does not record the weight' do
        expect { request }.not_to change(AnimalWeight, :count)
      end
    end

    context 'when not signed in' do
      it 'does not record the weight' do
        expect { request }.not_to change(AnimalWeight, :count)
      end
    end
  end

  describe 'DELETE destroy' do
    subject(:request) { delete domesticated_animal_weight_path(animal, weight) }

    let!(:weight) { create(:animal_weight, domesticated_animal: animal) }

    context 'when signed in as the owner' do
      before { sign_in owner }

      it 'removes the weight' do
        expect { request }.to change(AnimalWeight, :count).by(-1)
      end
    end

    context 'when signed in as someone else' do
      before { sign_in create(:member) }

      it 'keeps the weight' do
        expect { request }.not_to change(AnimalWeight, :count)
      end
    end
  end

  context 'when the feature is off' do
    before do
      Flipper.disable(:domesticated_animals)
      sign_in owner
    end

    it 'does not record weights' do
      post domesticated_animal_weights_path(animal), params: { animal_weight: attributes }
      expect(response).to have_http_status(:not_found)
    end
  end
end
