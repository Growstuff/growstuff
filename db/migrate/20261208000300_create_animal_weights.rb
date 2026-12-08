# frozen_string_literal: true

class CreateAnimalWeights < ActiveRecord::Migration[8.1]
  def change
    create_table :animal_weights do |t|
      t.references :domesticated_animal, null: false, foreign_key: true, index: false
      t.date :weighed_on, null: false
      # As it was entered, and in kilograms for comparing and charting.
      t.decimal :weight_quantity, precision: 9, scale: 3, null: false
      t.string :weight_unit, null: false
      t.decimal :si_weight, precision: 10, scale: 4, null: false
      t.timestamps
    end
    # One weight an animal a day, and an animal's weights in date order.
    add_index :animal_weights, %i(domesticated_animal_id weighed_on), unique: true
  end
end
