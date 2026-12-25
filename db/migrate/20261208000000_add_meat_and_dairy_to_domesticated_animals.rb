# frozen_string_literal: true

class AddMeatAndDairyToDomesticatedAnimals < ActiveRecord::Migration[8.1]
  def change
    add_column :domesticated_animals, :meat_animal, :boolean, null: false, default: false
    add_column :domesticated_animals, :dairy_animal, :boolean, null: false, default: false
  end
end
