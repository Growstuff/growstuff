# frozen_string_literal: true

module GrowstuffMcp
  module Tools
    class ListPlantings < Tool
      tool_name 'list_plantings'
      title 'List my plantings'
      description "List what is growing in the member's gardens and those they share, with the ids that add_harvest and add_job take. " \
                  'Leaves out finished and failed plantings.'
      input_schema(
        properties: {
          garden_id: { type: 'integer', description: 'Only plantings in this garden (from list_gardens).' },
          page:      PAGE_PROPERTY
        }
      )
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

      class << self
        private

        def run(member, garden_id: nil, page: 1)
          scope = Planting.current.where(garden_id: member.accessible_gardens.select(:id)).includes(:crop, :garden)
          scope = scope.where(garden_id: garden_id) if garden_id

          list_page(member, PlantingResource, scope, page: page) do |planting|
            { id: planting.id, crop: { id: planting.crop_id, name: planting.crop.name },
              garden: { id: planting.garden_id, name: planting.garden.name }, planted_at: planting.planted_at&.iso8601 }.compact
          end
        end
      end
    end
  end
end
