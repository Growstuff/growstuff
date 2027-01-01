# frozen_string_literal: true

module GrowstuffMcp
  module Tools
    class AddObservation < Tool
      tool_name 'add_observation'
      title 'Add a note'
      description 'Add a note about one of the member\'s plantings: something they saw or want to remember, such as it ' \
                  'flowering or wilting. Growstuff calls these observations, and members may say either. They are shown on ' \
                  'the planting\'s timeline, and are public on Growstuff.'
      input_schema(
        properties: {
          planting_id: { type: 'integer', description: 'From list_plantings.' },
          kind:        { type: 'string', enum: Observation::KINDS, description: 'Leave out if none of these fit.' },
          # A day on its own would be read as midnight UTC, which can be tomorrow or yesterday where the member is.
          observed_at: { type: 'string', format: 'date-time', pattern: 'T.*(Z|[+-]\d{2}:\d{2})$',
                         description: 'When they saw it, with the UTC offset where they are, such as 2026-12-30T12:00:00+13:00. ' \
                                      'Use midday if they only say the day. Not in the future. Leave out for now or today.' },
          description: { type: 'string', description: 'The note itself, in the member\'s words.' }
        },
        required:   ['planting_id']
      )
      annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

      class << self
        private

        def run(member, **attributes)
          describe(create(member, ObservationResource, attributes))
        end

        def describe(observation)
          {
            id:          observation.id,
            planting:    { id: observation.planting_id, crop: observation.planting.crop.name },
            kind:        observation.kind,
            observed_at: observation.observed_at.iso8601,
            description: observation.description.presence,
            url:         Rails.application.routes.url_helpers.observation_url(observation, host: Rails.configuration.x.api_base_url)
          }.compact
        end
      end
    end
  end
end
