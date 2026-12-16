# frozen_string_literal: true

class AddKeptForToDomesticatedAnimals < ActiveRecord::Migration[8.1]
  def change
    add_column :domesticated_animals, :kept_for, :string
  end
end
