# frozen_string_literal: true

# A member's jobs, ready to show as a notepad: on their jobs page, or, with a
# garden or animal, just the jobs for it. With no member, the scoped jobs are
# shown to a visitor who is only looking.
class JobsNotepad
  def initialize(member, garden: nil, animal: nil, pinned: [])
    @member = member
    @garden = garden
    @animal = animal
    @pinned = pinned
  end

  # The jobs grouped by when they are for. See JobList.
  def groups
    JobList.new(jobs, pinned: @pinned).groups
  end

  def done_this_week
    scope.finished_this_week.count
  end

  private

  def jobs
    @jobs ||= scope.preload({ garden: :garden_collaborators }, :owner, :jobbable, photo_associations: :photo)
      .order(Arel.sql('due_date IS NULL'), :due_date, :position, :created_at, :id).to_a.tap do |jobs|
      preload_mentions(jobs)
      preload_jobbables(jobs)
    end
  end

  def scope
    if @animal
      @animal.jobs
    elsif @garden
      Job.for_garden(@garden)
    elsif @member
      Job.for_member(@member)
    else
      Job.all
    end
  end

  # The notepad shows a planting's crop and garden and a seed's crop. Rails can't
  # load through a link that may be a crop, planting or seed, so each kind is
  # loaded on its own, in one query rather than one per job.
  def preload_jobbables(jobs)
    linked = (jobs.filter_map(&:jobbable) + jobs.flat_map(&:mention_targets)).uniq
    ActiveRecord::Associations::Preloader.new(records: linked.grep(Planting), associations: %i(crop alternate_name garden)).call
    ActiveRecord::Associations::Preloader.new(records: linked.grep(Seed), associations: :crop).call
  end

  def preload_mentions(jobs)
    index = jobs.flat_map { |job| [job.garden, job.jobbable].compact }
      .index_by { |target| [target.class.name, target.id.to_s] }
    jobs.flat_map(&:mention_references).group_by { |reference| reference['type'] }.each do |type, references|
      next unless (Job::JOBBABLE_TYPES + ['Garden']).include?(type)

      ids = references.pluck('id').map(&:to_s).uniq.reject { |id| index.key?([type, id]) }
      index.merge!(type.constantize.where(id: ids).index_by { |target| [type, target.id.to_s] }) if ids.any?
    end
    jobs.each { |job| job.mention_target_index = index }
  end
end
