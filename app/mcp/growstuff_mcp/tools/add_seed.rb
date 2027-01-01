# frozen_string_literal: true

module GrowstuffMcp
  module Tools
    class AddSeed < Tool
      tool_name 'add_seed'
      title 'Add seeds'
      description 'Record a packet of seeds the member has, such as seeds they bought. ' \
                  'Add one packet per call. Seed packets are public on Growstuff.'
      input_schema(
        properties: {
          crop_id:                 { type: 'integer', description: 'From find_crops.' },
          variety:                 { type: 'string', description: 'The variety, if the packet names one.' },
          description:             { type: 'string', description: 'Anything else worth keeping, such as a mix of crops in one packet.' },
          quantity:                { type: 'integer', description: 'How many seeds, if known.' },
          plant_before:            { type: 'string', format: 'date', description: 'The sow-by date on the packet (YYYY-MM-DD).' },
          source:                  { type: 'string', enum: Seed::SOURCE_VALUES, description: 'Where the seeds came from.' },
          brand:                   { type: 'string', description: 'The seed company or shop.' },
          organic:                 { type: 'string', enum: Seed::ORGANIC_VALUES },
          gmo:                     { type: 'string', enum: Seed::GMO_VALUES },
          heirloom:                { type: 'string', enum: Seed::HEIRLOOM_VALUES },
          days_until_maturity_min: { type: 'integer' },
          days_until_maturity_max: { type: 'integer' }
        },
        required:   ['crop_id']
      )
      annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

      class << self
        private

        def run(member, **attributes)
          SeedJson.call(create(member, SeedResource, attributes))
        end
      end
    end
  end
end
