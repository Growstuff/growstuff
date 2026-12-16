# frozen_string_literal: true

class CreateAnimalEggs < ActiveRecord::Migration[8.1]
  def change
    create_table :animal_eggs do |t|
      t.references :domesticated_animal, null: false, foreign_key: true, index: false
      t.date :laid_on, null: false
      t.integer :quantity, null: false
      t.timestamps
    end
    add_index :animal_eggs, %i(domesticated_animal_id laid_on), unique: true
  end
end
