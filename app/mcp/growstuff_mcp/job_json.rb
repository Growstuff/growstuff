# frozen_string_literal: true

module GrowstuffMcp
  # How a job is described to the assistant.
  module JobJson
    def self.call(job)
      {
        id:          job.id,
        name:        job.name,
        description: job.description.presence,
        due_date:    job.due_date&.iso8601,
        finished:    job.finished || false,
        garden:      job.garden&.then { |garden| { id: garden.id, name: garden.name } },
        about:       job.jobbable_type && { type: job.jobbable_type, id: job.jobbable_id },
        action:      job.action
      }.compact
    end
  end
end
