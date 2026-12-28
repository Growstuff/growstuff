# frozen_string_literal: true

class AddPredictedDatesToPlantings < ActiveRecord::Migration[8.1]
  def change
    change_table :plantings, bulk: true do |t|
      t.date :first_harvest_predicted_at, comment: "Worked out by PlantingPredictions."
      t.date :last_harvest_predicted_at, comment: "Worked out by PlantingPredictions."
      t.date :finish_predicted_at, comment: "Worked out by PlantingPredictions."
    end
  end
end
