# frozen_string_literal: true

class AddVarietyToPlantings < ActiveRecord::Migration[8.1]
  def up
    add_column :plantings, :variety, :string

    execute <<~SQL.squish
      UPDATE plantings
      SET variety = NULLIF(BTRIM(seeds.variety), '')
      FROM seeds
      WHERE plantings.parent_seed_id = seeds.id
    SQL
  end

  def down
    remove_column :plantings, :variety
  end
end
