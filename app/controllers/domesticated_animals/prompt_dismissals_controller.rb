# frozen_string_literal: true

module DomesticatedAnimals
  class PromptDismissalsController < ApplicationController
    include FeatureGated

    before_action :authenticate_member!
    require_feature :domesticated_animals

    def create
      current_member.dismiss_animals_prompt!
      redirect_to member_path(current_member, anchor: 'domesticated-animals'), notice: t('domesticated_animals.prompt.dismissed')
    end
  end
end
