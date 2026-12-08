# frozen_string_literal: true

module DomesticatedAnimals
  # An animal's owner recording the eggs it laid, and removing a record made by mistake.
  class EggsController < ApplicationController
    include FeatureGated

    require_feature :domesticated_animals

    before_action :authenticate_member!
    before_action :load_animal

    # A second record for the same day replaces the first, so the owner can correct the number.
    def create
      egg = @animal.eggs.find_or_initialize_by(laid_on: egg_params[:laid_on])
      authorize! :create, egg
      return render_not_laying unless @animal.lays_eggs?

      if egg.update(egg_params)
        redirect_to animal_eggs_path, notice: t('domesticated_animals.eggs.recorded')
      else
        redirect_to animal_eggs_path, alert: t('domesticated_animals.eggs.not_recorded', errors: egg.errors.full_messages.to_sentence)
      end
    end

    def destroy
      egg = @animal.eggs.find(params[:id])
      authorize! :destroy, egg
      egg.destroy!
      redirect_to animal_eggs_path, notice: t('domesticated_animals.eggs.removed')
    end

    private

    def load_animal
      @animal = DomesticatedAnimal.find(params[:domesticated_animal_id])
    end

    def render_not_laying
      redirect_to animal_eggs_path, alert: t('domesticated_animals.eggs.not_laying', animal: @animal.name)
    end

    def animal_eggs_path
      domesticated_animal_path(@animal, anchor: 'eggs')
    end

    def egg_params
      params.expect(animal_egg: %i(laid_on quantity))
    end
  end
end
