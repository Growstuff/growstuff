# frozen_string_literal: true

class TimelineService
  def self.member_query(member)
    query.where(owner_id: member.id)
  end

  # A timeline of events by people the member follows
  def self.followed_query(member)
    query.where(owner_id: [member.followed.pluck(:id)])
  end

  # What the timeline is made of, and the query for each kind of event.
  EVENT_QUERIES = {
    planting:          :plantings_query,
    harvest:           :harvests_query,
    post:              :posts_query,
    comment:           :comments_query,
    photo:             :photos_query,
    seed:              :seeds_query,
    planned_job:       :planned_jobs_query,
    job_finished:      :jobs_finished_query,
    like:              :likes_query,
    garden_layout:     :garden_layouts_query,
    transplant:        :transplants_query,
    planting_finished: :plantings_finished_query,
    seed_finished:     :seeds_finished_query,
    observation:       :observations_query,
    day_update:        :day_updates_query,
    animal_added:      :animals_added_query,
    animal_finished:   :animals_finished_query
  }.freeze
  DEFAULT_EVENTS = %i(planting harvest post comment photo seed planned_job job_finished like).freeze

  # Events of the given kinds, newest first. Garden layouts are only here when
  # asked for, since the timeline page has nothing to say about them; the same goes
  # for transplants, finished plantings and seeds, observations, days with comments, and animals.
  def self.query(kinds = DEFAULT_EVENTS)
    kinds.map { |kind| public_send(EVENT_QUERIES.fetch(kind)) }
      .reduce { |all, one| all.union_all(one) }
      .where.not(event_at: nil)
      .order(event_at: :desc)
  end

  # The events of the given kinds by the owners, leaving out the comments of any who aren't among the commenters.
  def self.by(owner_ids, kinds:, commenter_ids:)
    query(kinds).where(owner_id: owner_ids).where("event_type <> 'comment' OR owner_id IN (?)", commenter_ids)
  end

  # Animals as the day they were added.
  def self.animals_added_query
    DomesticatedAnimal
      .select(:id, "'animal_added' as event_type", 'domesticated_animals.created_at as event_at', :owner_id, 'null as crop_id')
  end

  # Animals as the day they died.
  def self.animals_finished_query
    DomesticatedAnimal.where(date_of_death: ..Time.zone.today)
      .select(:id, "'animal_finished' as event_type", 'domesticated_animals.date_of_death as event_at', :owner_id, 'null as crop_id')
  end

  # Days that have comments, as the day, so that they stay in a feed whatever became of what was done in them.
  def self.day_updates_query
    DayUpdate.where('day_updates.comments_count > 0')
      .select('day_updates.id', "'day_update' as event_type", 'day_updates.day as event_at', 'day_updates.owner_id', 'null as crop_id')
  end

  # What someone noticed about a planting, as the day they noticed it, by whoever wrote it down.
  def self.observations_query
    Observation.joins(:planting)
      .select('observations.id', "'observation' as event_type", 'observations.observed_at as event_at',
              'observations.author_id as owner_id', 'plantings.crop_id')
  end

  def self.garden_layouts_query
    Garden.where.not(layout_saved_at: nil)
      .select(:id, "'garden_layout' as event_type", 'gardens.layout_saved_at as event_at', :owner_id, 'null as crop_id')
  end

  def self.plantings_finished_query
    Planting.where(failed: [false, nil]).where(finished_at: ..Time.zone.today)
      .select(:id, "'planting_finished' as event_type", 'finished_at as event_at', :owner_id, :crop_id)
  end

  def self.seeds_finished_query
    Seed.where(finished_at: ..Time.zone.today)
      .select(:id, "'seed_finished' as event_type", 'seeds.finished_at as event_at', :owner_id, :crop_id)
  end

  def self.transplants_query
    PlantingHistory.joins(:planting)
      .select('planting_histories.id', "'transplant' as event_type", 'planting_histories.ended_on as event_at',
              'plantings.owner_id', 'plantings.crop_id')
  end

  def self.likes_query
    Like
      .select("likes.id",
              "'like' as event_type",
              "likes.created_at as event_at",
              "likes.member_id as owner_id",
              "null as crop_id")
  end

  # Jobs as the day they were crossed off.
  def self.jobs_finished_query
    Job.where(finished: true).where.not(finished_at: nil)
      .select(:id, "'job_finished' as event_type", 'jobs.finished_at as event_at', :owner_id, 'null as crop_id')
  end

  # Jobs as the day they were planned rather than the day they are due,
  # for a feed of what people have done.
  def self.planned_jobs_query
    Job.select(:id, "'job' as event_type", 'jobs.created_at as event_at', :owner_id, 'null as crop_id')
  end

  def self.plantings_query
    Planting.select(
      :id,
      "'planting' as event_type",
      'planted_at as event_at',
      :owner_id,
      :crop_id
    )
  end

  def self.harvests_query
    Harvest.select(
      :id,
      "'harvest' as event_type",
      'harvested_at as event_at',
      :owner_id,
      :crop_id
    )
  end

  def self.seeds_query
    Seed.select(
      :id,
      "'seed' as event_type",
      "seeds.created_at as event_at",
      :owner_id,
      :crop_id
    )
  end

  def self.posts_query
    Post.select(
      :id,
      "'post' as event_type",
      'posts.created_at as event_at',
      'author_id as owner_id',
      'null as crop_id'
    )
  end

  def self.comments_query
    Comment.select(
      :id,
      "'comment' as event_type",
      'comments.created_at as event_at',
      'author_id as owner_id',
      'null as crop_id'
    )
  end

  def self.photos_query
    Photo.select(
      :id,
      "'photo' as event_type",
      "photos.created_at as event_at",
      :owner_id,
      'null as crop_id'
    )
  end
end
