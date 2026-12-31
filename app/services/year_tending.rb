# frozen_string_literal: true

# The jobs a member did and the observations they made over a period, for their
# year in the garden. A job counts on the day it was crossed off, or, when that
# wasn't recorded, the day it was due. A job is planned when it has a due date.
class YearTending
  def initialize(member, period)
    @member = member
    @period = period
  end

  # Jobs crossed off in the period.
  def jobs_done
    @jobs_done ||= Job.where(owner_id: @member.id, finished: true)
      .where('COALESCE(CAST(jobs.finished_at AS date), jobs.due_date) BETWEEN ? AND ?', @period.begin, @period.end)
      .to_a
  end

  # Jobs due in the period, done or not.
  def planned_jobs
    @planned_jobs ||= Job.where(owner_id: @member.id, due_date: @period).to_a
  end

  def observations
    @observations ||= Observation.where(author_id:   @member.id,
                                        observed_at: @period.begin.beginning_of_day..@period.end.end_of_day).to_a
  end

  def job_date(job)
    job.finished_at&.to_date || job.due_date
  end

  def observation_date(observation)
    observation.observed_at.to_date
  end

  # What was noticed most often, such as flowering, and how many times.
  def most_observed_kind
    kind, count = observations.filter_map(&:kind).tally.max_by { |observed, times| [times, observed] }
    kind && { kind:, observations: count }
  end

  # The jobs, observations and first flowering of some plantings, such as those of the member's top crop.
  def for_plantings(planting_ids)
    observed = observations.select { |observation| planting_ids.include?(observation.planting_id) }
    flowerings = observed.select { |observation| observation.kind == 'flowering' }
    {
      jobs_done:         jobs_done.count { |job| job.jobbable_type == 'Planting' && planting_ids.include?(job.jobbable_id) },
      observations:      observed.size,
      first_flowered_on: flowerings.map { |observation| observation_date(observation) }.min
    }
  end

  # What GardenerTypes judges organisers and observers on.
  def type_metrics
    {
      planned_jobs:       planned_jobs.size,
      planned_jobs_done:  planned_jobs.count(&:finished),
      observations:       observations.size,
      observed_plantings: observations.map(&:planting_id).uniq.size
    }
  end
end
