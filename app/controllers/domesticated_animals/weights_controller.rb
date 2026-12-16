# frozen_string_literal: true

module DomesticatedAnimals
  # An animal's owner recording what it weighed, and removing a reading made by mistake.
  class WeightsController < ApplicationController
    include FeatureGated

    require_feature :domesticated_animals

    before_action :authenticate_member!
    before_action :load_animal

    # A second weight for the same day replaces the first, so the owner can correct a reading.
    def create
      weight = @animal.weights.find_or_initialize_by(weighed_on: weight_params[:weighed_on])
      authorize! :create, weight
      if weight.update(weight_params)
        redirect_to animal_weight_path, notice: t('domesticated_animals.weight.recorded')
      else
        errors = weight.errors.full_messages.to_sentence
        redirect_to animal_weight_path, alert: t('domesticated_animals.weight.not_recorded', errors:)
      end
    end

    def destroy
      weight = @animal.weights.find(params[:id])
      authorize! :destroy, weight
      weight.destroy!
      redirect_to animal_weight_path, notice: t('domesticated_animals.weight.removed')
    end

    private

    def load_animal
      @animal = DomesticatedAnimal.find(params[:domesticated_animal_id])
    end

    def animal_weight_path
      domesticated_animal_path(@animal, anchor: 'weight')
    end

    def weight_params
      params.expect(animal_weight: %i(weighed_on weight_quantity weight_unit))
    end
  end
end
