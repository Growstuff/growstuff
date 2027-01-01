# frozen_string_literal: true

module GrowstuffMcp
  module Tools
    class AddHarvest < Tool
      tool_name 'add_harvest'
      title 'Record a harvest'
      description 'Record something the member has picked. Give planting_id if it came from one of their plantings, which ' \
                  'also helps predict harvests, or crop_id if it didn\'t. Add one crop per call. Harvests are public on Growstuff.'
      input_schema(
        properties: {
          planting_id:     { type: 'integer', description: 'From list_plantings. The crop is taken from the planting.' },
          crop_id:         { type: 'integer', description: 'From find_crops, when there is no planting.' },
          harvested_at:    { type: 'string', format: 'date', description: 'The day it was picked (YYYY-MM-DD).' },
          plant_part:      { type: 'string', description: 'What was picked, such as "fruit", "leaf" or "root".' },
          quantity:        { type: 'number', minimum: 0, description: 'How many, counted in unit.' },
          unit:            { type: 'string', enum: Harvest::UNITS_VALUES.values, description: 'Needs quantity too.' },
          weight_quantity: { type: 'number', minimum: 0, description: 'What it weighed, in weight_unit.' },
          weight_unit:     { type: 'string', enum: Harvest::WEIGHT_UNITS_VALUES.values, description: 'Needs weight_quantity too.' },
          description:     { type: 'string', description: 'Anything else worth keeping, such as how it tasted.' }
        },
        required:   %w(harvested_at plant_part)
      )
      annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

      class << self
        private

        def run(member, plant_part:, **attributes)
          check_amounts(**attributes.slice(:quantity, :unit, :weight_quantity, :weight_unit))
          refuse!('Give planting_id or crop_id.') unless attributes[:planting_id] || attributes[:crop_id]

          describe(create(member, HarvestResource, attributes.merge(plant_part_id: find_plant_part(plant_part).id)))
        end

        # The model would drop a unit with no number, and keep a weight that could be in anything.
        def check_amounts(quantity: nil, unit: nil, weight_quantity: nil, weight_unit: nil)
          refuse!('Give quantity with unit.') if unit && !quantity
          refuse!('Give weight_quantity and weight_unit together.') if weight_quantity.nil? ^ weight_unit.nil?
        end

        def find_plant_part(name)
          PlantPart.find_by('lower(name) = ?', name.strip.downcase) ||
            refuse!("plant_part must be one of: #{PlantPart.order(:name).pluck(:name).to_sentence}.")
        end

        def describe(harvest)
          {
            id:              harvest.id,
            crop:            { id: harvest.crop_id, name: harvest.crop.name },
            planting_id:     harvest.planting_id,
            harvested_at:    harvest.harvested_at.iso8601,
            plant_part:      harvest.plant_part.name,
            quantity:        harvest.quantity&.to_f,
            unit:            harvest.unit.presence,
            weight_quantity: harvest.weight_quantity&.to_f,
            weight_unit:     harvest.weight_unit.presence,
            description:     harvest.description.presence,
            url:             Rails.application.routes.url_helpers.harvest_url(harvest, host: Rails.configuration.x.api_base_url)
          }.compact
        end
      end
    end
  end
end
