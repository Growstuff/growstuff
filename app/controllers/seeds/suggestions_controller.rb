# frozen_string_literal: true

require 'will_paginate/array'

# What was read on the photos of a member's seed packets: all that is waiting for them, and their answer for each
# seed, which is to save the facts they ticked, or none.
module Seeds
  class SuggestionsController < ApplicationController
    PER_PAGE = 10

    before_action :authenticate_member!
    before_action :load_suggestions, except: :index

    def index
      @waiting = SeedSuggestions.waiting_for(current_member).paginate(page: params[:page], per_page: PER_PAGE)
    end

    # The owner has changed their mind, and wants to see those they dismissed.
    def create
      go_back(@suggestions.bring_back)
    end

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

    # To the list if they answered there, otherwise to the seed.
    def go_back(saved, notice = nil)
      message = saved ? { notice: } : { alert: @seed.errors.full_messages.to_sentence }
      redirect_to params[:return] == 'list' ? suggestions_seeds_path : seed_path(@seed, anchor: 'facts'), message
    end
  end
end
