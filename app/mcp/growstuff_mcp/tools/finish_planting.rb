# frozen_string_literal: true

module GrowstuffMcp
  module Tools
    class FinishPlanting < Tool
      tool_name 'finish_planting'
      title 'Finish a planting'
      description 'Mark one of the member\'s plantings as finished, when it has been pulled out, has died back or is otherwise ' \
                  'over. It then leaves list_plantings. To record a last harvest from it, use add_harvest as well.'
      input_schema(
        properties: {
          planting_id: { type: 'integer', description: 'From list_plantings.' },
          finished_at: { type: 'string', format: 'date', description: 'The day it finished (YYYY-MM-DD), after the day it was planted.' }
        },
        required:   %w(planting_id finished_at)
      )
      annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

      class << self
        private

        def run(member, planting_id:, finished_at:)
          describe(update(member, PlantingResource, planting_id, { finished: true, finished_at: finished_at }))
        end

        def describe(planting)
          {
            id:          planting.id,
            crop:        { id: planting.crop_id, name: planting.crop.name },
            planted_at:  planting.planted_at&.iso8601,
            finished:    planting.finished,
            finished_at: planting.finished_at.iso8601,
            url:         Rails.application.routes.url_helpers.planting_url(planting, host: Rails.configuration.x.api_base_url)
          }.compact
        end
      end
    end
  end
end
