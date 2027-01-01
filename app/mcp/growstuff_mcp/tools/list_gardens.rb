# frozen_string_literal: true

module GrowstuffMcp
  module Tools
    class ListGardens < Tool
      tool_name 'list_gardens'
      title 'List my gardens'
      description "List the member's active gardens, with the ids that add_job takes."
      input_schema(properties: { page: PAGE_PROPERTY })
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

      class << self
        private

        def run(member, page: 1)
          list_page(member, GardenResource, member.gardens.active, page: page) do |garden|
            { id: garden.id, name: garden.name, location: garden.location }
          end
        end
      end
    end
  end
end
