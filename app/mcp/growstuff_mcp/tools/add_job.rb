# frozen_string_literal: true

module GrowstuffMcp
  module Tools
    class AddJob < Tool
      # Animals are left out, as no tool lists them.
      ABOUT_TYPES = (Job::JOBBABLE_TYPES - ['DomesticatedAnimal']).freeze

      tool_name 'add_job'
      title 'Add a job'
      description 'Add a job to the member\'s to-do list. Jobs are public on Growstuff. ' \
                  'A job can be about a crop, a planting or a seed packet, and can be in one of the member\'s gardens.'
      input_schema(
        properties: {
          name:        { type: 'string', description: 'What to do, such as "Sow woad".' },
          description: { type: 'string' },
          due_date:    { type: 'string', format: 'date', description: 'YYYY-MM-DD' },
          garden_id:   { type: 'integer', description: 'From list_gardens.' },
          about_type:  { type: 'string', enum: ABOUT_TYPES, description: 'What the job is about.' },
          about_id:    { type: 'integer', description: 'Its id, from find_crops, list_plantings or list_seeds.' },
          action:      { type: 'string', enum: Job::ACTION_JOBBABLES.keys,
                         description: 'plant (about a crop or seed) or harvest (about a crop or planting).' }
        },
        required:   ['name']
      )
      annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: false, open_world_hint: false)

      class << self
        private

        def run(member, name:, about_type: nil, about_id: nil, **attributes)
          job = create(member, JobResource, attributes.merge(name: name, jobbable_type: about_type, jobbable_id: about_id))
          JobJson.call(job)
        end
      end
    end
  end
end
