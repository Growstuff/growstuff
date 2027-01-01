# frozen_string_literal: true

module GrowstuffMcp
  module Tools
    class UpdateJob < Tool
      tool_name 'update_job'
      title 'Change a job'
      description 'Change one of the member\'s jobs: mark it done (finished: true), reschedule it (due_date), ' \
                  'or change its name or description. Only the fields given are changed.'
      input_schema(
        properties: {
          id:          { type: 'integer', description: 'From list_jobs.' },
          finished:    { type: 'boolean' },
          due_date:    { type: 'string', format: 'date', description: 'YYYY-MM-DD' },
          name:        { type: 'string' },
          description: { type: 'string' }
        },
        required:   ['id']
      )
      annotations(read_only_hint: false, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

      class << self
        private

        def run(member, id:, **attributes)
          JobJson.call(update(member, JobResource, id, attributes))
        end
      end
    end
  end
end
