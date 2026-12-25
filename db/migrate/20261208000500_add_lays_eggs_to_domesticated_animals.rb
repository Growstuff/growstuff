# frozen_string_literal: true

class AddLaysEggsToDomesticatedAnimals < ActiveRecord::Migration[8.1]
  def change
    add_column :domesticated_animals, :lays_eggs, :boolean, null: false, default: false
  end
end
