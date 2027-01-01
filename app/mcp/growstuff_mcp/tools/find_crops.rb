# frozen_string_literal: true

module GrowstuffMcp
  module Tools
    class FindCrops < Tool
      tool_name 'find_crops'
      title 'Find crops'
      description 'Search Growstuff crops by name, to get the crop id that add_seed and add_job need. ' \
                  'Matches common and scientific names, and names close to them.'
      input_schema(
        properties: {
          name: { type: 'string', description: 'A crop name, such as "woad" or "Japanese indigo".' }
        },
        required:   ['name']
      )
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

      class << self
        private

        def run(member, name:)
          list(member, CropResource, Crop.search_by_name(name), page: { size: 10 }).map do |crop|
            { id: crop.id, name: crop.name, scientific_names: crop.scientific_names.map(&:name), parent: crop.parent&.name }
          end
        end
      end
    end
  end
end
