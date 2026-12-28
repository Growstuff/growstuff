# frozen_string_literal: true

# The owner's answer to what was read on the photos of their seed's packet: save the facts they ticked, or none.
module Seeds
  class SuggestionsController < ApplicationController
    before_action :authenticate_member!
    before_action :load_suggestions

    def update
      go_back(@suggestions.accept(Array(params[:accept]).map(&:to_s)), t('.saved'))
    end

    def destroy
      go_back(@suggestions.dismiss, t('.dismissed'))
    end

    private

    def load_suggestions
      @seed = Seed.find_by!(slug: params[:seed_slug])
      authorize! :update, @seed
      @suggestions = SeedSuggestions.new(@seed)
    end

    def go_back(saved, notice)
      message = saved ? { notice: } : { alert: @seed.errors.full_messages.to_sentence }
      redirect_to seed_path(@seed, anchor: 'facts'), message
    end
  end
end
