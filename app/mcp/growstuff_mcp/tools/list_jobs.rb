# frozen_string_literal: true

module GrowstuffMcp
  module Tools
    class ListJobs < Tool
      tool_name 'list_jobs'
      title 'List my jobs'
      description "List the member's garden jobs (their to-do list), soonest due first. " \
                  'Includes jobs in gardens they share. Leaves out finished jobs unless asked.'
      input_schema(
        properties: {
          include_finished: { type: 'boolean', description: 'Also list finished jobs. Defaults to false.' },
          due_before:       { type: 'string', format: 'date',
                              description: 'Only jobs due on or before this day (YYYY-MM-DD). Leaves out jobs with no due date.' },
          page:             PAGE_PROPERTY
        }
      )
      annotations(read_only_hint: true, destructive_hint: false, idempotent_hint: true, open_world_hint: false)

      class << self
        private

        def run(member, include_finished: false, due_before: nil, page: 1)
          scope = Job.for_member(member).includes(:garden)
          scope = scope.active unless include_finished
          scope = scope.where(due_date: ..Date.iso8601(due_before)) if due_before

          # By id too, so that jobs due on the same day stay in order from page to page.
          list_page(member, JobResource, scope, page: page, sort: 'due_date,id') { |job| JobJson.call(job) }
        rescue Date::Error
          raise Graphiti::Errors::InvalidFilterValue.new(JobResource, :due_before, due_before)
        end
      end
    end
  end
end
