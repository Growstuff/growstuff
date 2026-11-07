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
  scope :for_member, ->(member) {
    return all unless member

    garden_ids = member.accessible_gardens.select('gardens.id')
    planting_ids = Planting.unscoped.where(garden_id: garden_ids).select('plantings.id')

    where(jobs: { owner_id: member.id })
      .or(where(jobs: { garden_id: garden_ids }))
      .or(where(jobs: { jobbable_type: 'Planting', jobbable_id: planting_ids }))
  }
  scope :for_garden, ->(garden) {
    planting_ids = Planting.unscoped.where(garden_id: garden.id).select('plantings.id')
    where(jobs: { garden_id: garden.id })
      .or(where(jobs: { jobbable_type: 'Planting', jobbable_id: planting_ids }))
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

  # Older jobs keep their original links until their mentions are edited.
  def mention_references
    return mentions unless mentions.nil?

    [garden, jobbable].compact.map { |target| { 'type' => target.class.name, 'id' => target.id } }
  end

  def mention_targets
    mention_references.filter_map do |reference|
      type = reference['type']
      type.constantize.find_by(id: reference['id']) if (JOBBABLE_TYPES + ['Garden']).include?(type)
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

    mentions.each do |reference|
      type = reference['type']
      target = (type.constantize.find_by(id: reference['id']) if (JOBBABLE_TYPES + ['Garden']).include?(type))
      if target.nil? || (target.respond_to?(:owner_id) && target.owner_id != owner_id)
        errors.add(:mentions, :invalid)
      end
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

    if jobbable.is_a?(Planting)
      return if jobbable.owner_id == owner_id ||
                jobbable.garden&.owner_id == owner_id ||
                jobbable.garden&.garden_collaborators&.exists?(member_id: owner_id)
    elsif jobbable.respond_to?(:owner_id) && jobbable.owner_id == owner_id
      return
    elsif !jobbable.respond_to?(:owner_id)
      return
    end

    errors.add(:jobbable, :invalid)
  end
end
