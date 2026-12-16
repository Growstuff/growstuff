# frozen_string_literal: true

module DomesticatedAnimals
  class PromptDismissalsController < ApplicationController
    include FeatureGated

    before_action :authenticate_member!
    require_feature :domesticated_animals

    def create
      current_member.dismiss_animals_prompt!
      redirect_back_or_to member_domesticated_animals_path(current_member), notice: t('domesticated_animals.prompt.dismissed')
    end
  end
end
