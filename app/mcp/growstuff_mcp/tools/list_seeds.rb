# frozen_string_literal: true

module GrowstuffMcp
  module Tools
    class ListSeeds < Tool
      tool_name 'list_seeds'
      title 'List my seeds'
      description "List the member's seed packets that aren't used up, optionally for one crop."
      input_schema(
        properties: {
          crop_id: { type: 'integer', description: 'Only seeds of this crop (from find_crops).' },
          page:    PAGE_PROPERTY
        }
      )
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

      class << self
        private

        def run(member, crop_id: nil, page: 1)
          scope = Seed.where(owner: member).active.includes(:crop)
          scope = scope.where(crop_id: crop_id) if crop_id

          list_page(member, SeedResource, scope, page: page) { |seed| SeedJson.call(seed) }
        end
      end
    end
  end
end
