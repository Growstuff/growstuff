# frozen_string_literal: true

# Works out a planting's predicted dates again, after it or its crop changed. See PlantingPredictions.
class RefreshPlantingPredictionsJob < ApplicationJob
  queue_as :default

  discard_on ActiveJob::DeserializationError

  def perform(planting)
    PlantingPredictions.refresh(planting)
  end
end
