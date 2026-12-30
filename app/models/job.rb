# frozen_string_literal: true

class Job < ApplicationRecord
  extend FriendlyId
  include Ownable
  include Finishable
  include PhotoCapable
  include Commentable

  belongs_to :garden, optional: true
  belongs_to :jobbable, polymorphic: true, optional: true
  # The template step this job was made from, if it was.
  belongs_to :crop_job_step, optional: true

  JOBBABLE_TYPES = %w(Crop Planting Seed DomesticatedAnimal).freeze
  # What each action can be about: plant a crop or the seeds of it, harvest a crop
  # or a planting of it.
  ACTION_JOBBABLES = { 'plant' => %w(Crop Seed), 'harvest' => %w(Crop Planting) }.freeze

  enum :action, ACTION_JOBBABLES.keys.index_with(&:itself), prefix: true, validate: { allow_nil: true }

  scope :active, -> { where(finished: [false, nil]) }
  scope :finished_this_week, -> { where(finished: true, finished_at: Time.zone.now.beginning_of_week..) }
  scope :for_member, lambda { |member|
    return all unless member

    garden_ids = member.accessible_gardens.select('gardens.id')
    planting_ids = Planting.unscoped.where(garden_id: garden_ids).select('plantings.id')

    where(jobs: { owner_id: member.id })
      .or(where(jobs: { garden_id: garden_ids }))
      .or(where(jobs: { jobbable_type: 'Planting', jobbable_id: planting_ids }))
      .or(mentioned_in_gardens(garden_ids))
  }
  scope :for_garden, lambda { |garden|
    planting_ids = Planting.unscoped.where(garden_id: garden.id).select('plantings.id')
    where(jobs: { garden_id: garden.id })
      .or(where(jobs: { jobbable_type: 'Planting', jobbable_id: planting_ids }))
      .or(mentioned_in_gardens(garden.id))
  }

  scope :mentioned_in_gardens, lambda { |garden_ids|
    gardens = Garden.where(id: garden_ids).where(
      "jobs.mentions @> jsonb_build_array(jsonb_build_object('type', 'Garden', 'id', gardens.id))"
    )
    plantings = Planting.unscoped.where(garden_id: garden_ids).where(
      "jobs.mentions @> jsonb_build_array(jsonb_build_object('type', 'Planting', 'id', plantings.id))"
    )
    where(gardens.arel.exists).or(where(plantings.arel.exists))
  }

  friendly_id :job_slug, use: %i(slugged finders)

  validates :name, presence: true
  validates :slug, uniqueness: true
  # The add form sends these empty when the job is not linked to anything.
  normalizes :jobbable_type, with: ->(type) { type.presence }
  validates :jobbable_type, inclusion: { in: JOBBABLE_TYPES }, allow_nil: true
  validate :action_goes_with_jobbable, if: :action
  validate :jobbable_is_the_owners, if: -> { jobbable_id_changed? || jobbable_type_changed? }
  validate :animal_feature_enabled, if: -> { jobbable_id_changed? || jobbable_type_changed? }
  validate :mentions_are_available

  before_validation :set_garden_from_planting
  before_validation :sync_mentions_with_links
  before_save :stamp_finished_at, if: :finished_changed?

  delegate :login_name, :slug, to: :owner, prefix: true
  delegate :name, to: :garden, prefix: true, allow_nil: true

  def job_slug
    "#{owner.login_name}-#{name}-#{id}".downcase.tr(' ', '-')
  end

  def to_s
    name
  end

  # What a comment on it says it is on, and who to tell.
  def subject
    name
  end

  def author
    owner
  end

  attr_writer :mention_target_index
  attr_accessor :copied_garden_id, :copied_planting_id

  # Older jobs keep their original links until their mentions are edited.
  def mention_references
    return mentions unless mentions.nil?

    [garden, jobbable].compact.map { |target| { 'type' => target.class.name, 'id' => target.id } }
  end

  def mention_targets
    return [garden, jobbable].compact if mentions.nil?

    mention_references.filter_map do |reference|
      type = reference['type']
      next unless (JOBBABLE_TYPES + ['Garden']).include?(type)

      if @mention_target_index
        @mention_target_index[[type, reference['id'].to_s]]
      else
        type.constantize.find_by(id: reference['id'])
      end
    end
  end

  # The planting a job is about, if it is about one. The form, Copy and the API
  # speak of plantings; the link itself is the jobbable.
  def planting
    jobbable if jobbable_type == 'Planting'
  end

  def planting=(planting)
    self.jobbable = planting
  end

  def planting_id
    jobbable_id if jobbable_type == 'Planting'
  end

  # Nothing chosen on the form leaves the job about whatever it was about.
  def planting_id=(id)
    self.jobbable = Planting.find_by(id:) if id.present?
  end

  # The photo taken before or after the job was done, if there is one. Of those
  # with the label, the first added. Uses the loaded photos, so a list of jobs
  # can load them all at once.
  def photo_at(moment)
    photo_associations.select { |association| association.label == moment }.min_by(&:id)&.photo
  end

  def planting_name
    planting&.crop_name
  end

  private

  def sync_mentions_with_links
    return if mentions.nil?

    replacements = []
    if new_record?
      # Copies submit their original links alongside the form's new choices.
      replacements << ['Garden', copied_garden_id, garden] if !copied_garden_id.nil? && copied_garden_id.to_s != garden_id.to_s
      replacements << ['Planting', copied_planting_id, planting] if !copied_planting_id.nil? && copied_planting_id.to_s != planting_id.to_s
    else
      return if will_save_change_to_mentions?

      replacements << ['Garden', garden_id_in_database, garden] if will_save_change_to_garden_id?
      if will_save_change_to_jobbable_type? || will_save_change_to_jobbable_id?
        replacements << [jobbable_type_in_database, jobbable_id_in_database, jobbable]
      end
    end
    replacements.each do |type, id, target|
      self.mentions = mentions.reject { |reference| reference['type'] == type && reference['id'].to_s == id.to_s }
      reference = target && { 'type' => target.class.name, 'id' => target.id }
      self.mentions += [reference] if reference && mentions.exclude?(reference)
    end
  end

  def animal_feature_enabled
    return unless jobbable_type == 'DomesticatedAnimal'
    return if Feature.enabled?(:domesticated_animals, owner)

    errors.add(:jobbable, :invalid)
  end

  def set_garden_from_planting
    # Template jobs follow the planting when it moves, rather than belonging to its old garden too.
    return if crop_job_step

    self.garden ||= planting.garden if planting
  end

  def mentions_are_available
    return if mentions.nil?

    # Existing links may disappear after they were saved; they must not prevent editing the job.
    (mentions - Array(mentions_in_database)).each do |reference|
      type = reference['type']
      target = (type.constantize.find_by(id: reference['id']) if (JOBBABLE_TYPES + ['Garden']).include?(type))
      errors.add(:mentions, :invalid) unless target_available_to_owner?(target)
    end
  end

  def stamp_finished_at
    self.finished_at = (Time.zone.now if finished)
  end

  def action_goes_with_jobbable
    errors.add(:action, :cannot_be_about_that) unless ACTION_JOBBABLES.fetch(action, []).include?(jobbable_type)
  end

  # A job about something is about something that is there. Plantings, seeds and animals are a member's own: a job can't
  # be about someone else's. Plantings in gardens the member collaborates on or owns are also allowed.
  def jobbable_is_the_owners
    return unless JOBBABLE_TYPES.include?(jobbable_type)
    return errors.add(:jobbable, :required) if jobbable.nil?

    return if target_available_to_owner?(jobbable)

    errors.add(:jobbable, :invalid)
  end

  def target_available_to_owner?(target)
    return false if target.nil?
    return true unless target.respond_to?(:owner_id)
    return true if target.owner_id == owner_id
    return target.garden_collaborators.exists?(member_id: owner_id) if target.is_a?(Garden)
    return false unless target.is_a?(Planting)

    target.garden&.owner_id == owner_id ||
      target.garden&.garden_collaborators&.exists?(member_id: owner_id)
  end
end
