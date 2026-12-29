# frozen_string_literal: true

# The grower's answer to the jobs their seed's packet suggests for a planting: add those they ticked, or none.
module Plantings
  class PacketJobsController < ApplicationController
    before_action :authenticate_member!
    before_action :load_planting

    def create
      jobs = PacketJobs.new(@planting).add(Array(params[:add]).map(&:to_s))
      redirect_to planting_path(@planting, anchor: 'jobs'), notice: (t('.added', count: jobs.size) if jobs.any?)
    end

    def destroy
      PacketJobs.new(@planting).dismiss
      redirect_to planting_path(@planting)
    end

    private

    def load_planting
      @planting = current_member.plantings.find_by!(slug: params[:planting_slug])
      authorize! :update, @planting
    end
  end
end
