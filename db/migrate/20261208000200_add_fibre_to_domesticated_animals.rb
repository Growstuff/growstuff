# frozen_string_literal: true

class AddFibreToDomesticatedAnimals < ActiveRecord::Migration[8.1]
  def change
    add_column :domesticated_animals, :fibre_animal, :boolean, null: false, default: false
  end
end
