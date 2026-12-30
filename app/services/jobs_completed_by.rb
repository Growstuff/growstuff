# frozen_string_literal: true

# Jobs an activity may have completed. Recording the activity is not consent to
# finish a job: these are only candidates to offer to the member.
class JobsCompletedBy
  def self.call(record, member)
    jobs = member.jobs.active
    if record.is_a?(Planting)
      matches = jobs.where(action: 'plant', jobbable: record.crop)
      matches = matches.or(jobs.where(action: 'plant', jobbable: record.parent_seed)) if record.parent_seed
      garden_id = record.garden_id
    else
      return jobs.none unless record.planting

      matches = jobs.where(action: 'harvest', jobbable: record.planting)
      garden_id = record.planting.garden_id
    end
    matches.where(garden_id: [nil, garden_id]).order(:due_date, :id)
  end
end
