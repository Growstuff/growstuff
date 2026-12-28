# frozen_string_literal: true

class Planting < ApplicationRecord
  extend FriendlyId
  include PhotoCapable
  include Finishable
  include Ownable
  include PredictPlanting
  include PredictHarvest
  include Likeable
  include Jobbable
  include Commentable

  friendly_id :planting_slug, use: %i(slugged finders)

  # Constants
  SUNNINESS_VALUES = %w(sun semi-shade shade).freeze
  # The most individual plants the layout grid will draw for one planting.
  MAX_PLANTS = 100
  # How long a finished planting stays in the daily weather update: its last days of weather trail real time.
  WEATHER_FINISHED_DAYS = 30
  # The weather shown, and collected, goes back no further than this from the last day, however long ago it was planted.
  WEATHER_WINDOW_DAYS = 365
  # A planting nobody has said finished is abandoned once it is this many days past when it should have.
  ABANDONED_AFTER_DAYS = 365
  # Attributes whose change means the predicted dates (see PlantingPredictions) are worth working out again.
  PREDICTION_INPUTS = %w(planted_at crop_id garden_id failed finished).freeze
  PLANTED_FROM_VALUES = [
    'seed', 'seedling', 'cutting', 'volunteer', 'root division', 'runner',
    'bulb', 'root/tuber', 'bare root plant', 'advanced plant',
    'graft', 'layering'
  ].freeze

  belongs_to :garden
  belongs_to :crop, counter_cache: true
  belongs_to :alternate_name, optional: true
  belongs_to :source_planting, class_name: 'Planting', optional: true, inverse_of: :transplanted_plantings
  has_many :transplanted_plantings, class_name: 'Planting', foreign_key: :source_planting_id,
                                  inverse_of: :source_planting, dependent: :nullify
  # The gardens it was in before the one it is in now, oldest first.
  has_many :histories, -> { order(:ended_on, :id) }, class_name: 'PlantingHistory', dependent: :destroy, inverse_of: :planting
  has_many :harvests, dependent: :destroy
  has_many :observations, dependent: :destroy
  # What it went through, from its weather: see PlantingCondition.
  has_many :conditions, class_name: 'PlantingCondition', dependent: :delete_all, inverse_of: :planting
  # One per individual plant, for placing on the garden's layout grid. Made the
  # first time the garden's layout is used (Garden#prepare_layout), not for every
  # planting, as most plantings never go on a layout.
  has_many :plants, dependent: :destroy

  # Once a planting is on a layout, keep its plants in step with its quantity.
  before_save :follow_parent_seed_variety, if: :parent_seed_id_changed?
  before_create :remember_seed_plant_before
  after_update :sync_plants, if: -> { saved_change_to_quantity? && plants.exists? }
  # The event that has the predicted dates worked out again, off the request.
  after_commit :refresh_predictions_later, on: %i(create update), if: :prediction_inputs_changed?

  scope :current, -> { where.not(finished: true).where.not(failed: true) }
  # The plantings the daily weather update collects for: planted, in a garden with a place that isn't a nursery, and
  # still growing or finished recently enough that their last days, which lag, may not be in yet.
  scope :weather_tracked, lambda { |today = Time.zone.today|
    where.not(failed: true).where(planted_at: ..today)
      .where('plantings.finished IS NOT TRUE OR plantings.finished_at >= ?', today - WEATHER_FINISHED_DAYS)
      .joins(:garden).merge(Garden.located_for_weather)
  }

  #
  # Ancestry of food
  belongs_to :parent_seed, class_name: 'Seed', # parent,
                           optional:   true,
                           inverse_of: :child_plantings
  has_many :child_seeds, class_name:  'Seed', # children
                         foreign_key: 'parent_planting_id',
                         inverse_of:  :parent_planting,
                         dependent:   :nullify
  has_one :seedling, class_name: 'PlantingSeedling', dependent: :destroy, inverse_of: :planting
  accepts_nested_attributes_for :seedling, update_only: true

  ##
  ## Scopes
  scope :located, lambda {
    joins(:garden)
      .where.not(gardens: { location: '' })
      .where.not(gardens: { latitude: nil })
      .where.not(gardens: { longitude: nil })
  }
  scope :active, -> { where(finished: false, failed: false).where('finished_at IS NULL OR finished_at < ?', Time.zone.now) }
  scope :failed, -> { where(failed: true) }
  scope :annual, -> { joins(:crop).where(crops: { perennial: false }) }
  scope :perennial, -> { joins(:crop).where(crops: { perennial: true }) }
  scope :recent, -> { order(created_at: :desc) }
  scope :has_harvests, -> { where('plantings.harvests_count > 0') }
  scope :one_per_owner, lambda {
    joins("JOIN members m ON (m.id=plantings.owner_id)
           LEFT OUTER JOIN plantings p2
           ON (m.id=p2.owner_id AND plantings.id < p2.id)").where("p2 IS NULL")
  }

  ##
  ## Delegations
  delegate :name, :slug, :en_wikipedia_url, :default_scientific_name, :plantings_count, :perennial,
           to: :crop, prefix: true
  delegate :login_name, :slug, :location, to: :owner, prefix: true
  delegate :slug, to: :planting, prefix: true
  delegate :slug, :name, to: :garden, prefix: true

  delegate :annual?, :perennial?, :svg_icon, to: :crop
  delegate :location, :longitude, :latitude, :weather_located?, :weather_cell, :frost_danger, to: :garden

  ##
  ## Validations
  validates :garden, presence: true
  validates :crop, presence: true, approved: { message: :crop_must_be_approved }
  validate :alternate_name_must_belong_to_crop
  validate :finished_must_be_after_planted
  validate :owner_must_match_garden_owner
  validate :cannot_be_finished_and_failed
  validates :quantity, allow_nil: true, numericality: {
    only_integer: true, greater_than_or_equal_to: 0
  }
  validates :hardiness, inclusion: { in: Hardiness::VALUES }
  normalizes :variety, with: ->(value) { value.presence }
  validates :variety, length: { maximum: 100 }
  validates :sunniness, allow_blank: true, inclusion: {
    in: SUNNINESS_VALUES, message: :not_a_valid_sunniness
  }
  normalizes :planted_from, with: ->(value) { value.presence }
  validates :planted_from, allow_blank: true, inclusion: {
    in: PLANTED_FROM_VALUES, message: :not_a_valid_planting_method
  }
  validates :overall_rating, allow_blank: true, numericality: {
    only_integer: true, greater_than_or_equal_to: 1, less_than_or_equal_to: 5
  }
  validates :short_code, length: { is: 4 }, format: { with: /\A[2-9A-HJ-NP-Z]{4}\z/ },
                         uniqueness: { scope: :owner_id, allow_nil: true }

  SHORT_CODE_CHARS = %w[2 3 4 5 6 7 8 9 A B C D E F G H J K L M N P Q R S T U V W X Y Z].freeze

  before_validation :assign_short_code
  before_validation :copy_seed_variety, on: :create
  before_save :assign_short_code

  def self.random_short_code
    Array.new(4) { SHORT_CODE_CHARS.sample }.join
  end

  def self.generate_short_code(owner = nil)
    loop do
      code = random_short_code
      next if owner && where(owner_id: owner.id, short_code: code).exists?

      break code
    end
  end

  def subject
    to_s
  end

  def author
    owner
  end

  def planting_slug
    [
      owner.login_name,
      garden.present? ? garden.name : 'null',
      crop.present? ? crop.name : 'null'
    ].join('-').tr(' ', '-').downcase
  end

  # The name the owner wants to see: their chosen alternate name, else the crop's primary name
  def display_name
    alternate_name&.name.presence || crop.name
  end

  # stringify as "beet in Skud's backyard" or similar
  def to_s
    I18n.t('plantings.string', crop: display_name, garden: garden.name, owner:)
  end

  def finished?
    (finished || (finished_at.present? && finished_at <= Time.zone.today)) && !failed?
  end

  def failed?
    failed
  end

  def planted?
    planted_at.present? && planted_at <= Time.zone.today
  end

  # Planted in the future: the member has planned this, but it isn't in the ground yet.
  def planned?
    planted_at.present? && planted_at > Time.zone.today
  end

  # How many individual plants this planting is. A blank quantity means nobody
  # said, which we treat as a single plant so it still has something to place;
  # zero is none, as when every plant has gone to the compost.
  #
  # Capped: a planting of a thousand seedlings would be a thousand rows and a
  # thousand circles on the bed, which is neither drawable nor useful. Past the
  # cap the layout shows MAX_PLANTS of them and the planting's own quantity
  # stays whatever the member set.
  def plant_count
    return 1 if quantity.nil?

    quantity.clamp(0, MAX_PLANTS)
  end

  # Whether the bed is showing fewer plants than the planting says it has.
  def plants_capped?
    quantity.to_i > MAX_PLANTS
  end

  # Moves this planting into another garden, on the day given, and keeps a record
  # of the garden it was in. It stays one planting, with its sow date, photos and
  # harvests. A partial quantity creates a linked planting instead. If it can't
  # be moved, the returned planting has errors.
  def transplant_to(garden, on: Time.zone.today, quantity: nil)
    return split_transplant_to(garden, on:, amount: quantity) unless quantity.nil?

    histories.build(garden: self.garden, started_on: histories.filter_map(&:ended_on).max || planted_at, ended_on: on)
    update(garden:)
    self
  end

  # Lock the source so two requests cannot transplant the same seedlings twice.
  def split_transplant_to(garden, on:, amount:)
    result = self
    with_lock do
      unless amount.to_s.match?(/\A[1-9]\d*\z/) && quantity.present? && amount.to_i <= quantity
        errors.add(:quantity, :invalid)
        next
      end
      if amount.to_i == quantity
        result = transplant_to(garden, on:)
        next
      end

      result = dup
      result.assign_attributes(quantity: amount.to_i, source_planting: self, slug: nil, short_code: nil, harvests_count: 0)
      histories.each do |history|
        result.histories.build(history.attributes.except('id', 'planting_id', 'created_at', 'updated_at'))
      end
      result.transplant_to(garden, on:)
      raise ActiveRecord::Rollback if result.errors.any?

      update!(quantity: quantity - amount.to_i)
    end
    result
  end

  # The stay in a garden that keeps plants safe from frost (a nursery, a greenhouse, indoors) the planting began in, as the
  # PlantingHistory that says where and until when, or nil when it didn't begin in one.
  def frost_safe_stay
    first = histories.first
    first if first&.garden&.frost_safe?
  end

  # Sown after the year its seed packet said to plant it by.
  def sown_from_expired_seeds?
    seed_plant_before.present? && planted_at.present? && planted_at > seed_plant_before
  end

  def growing?
    planted? && !finished?
  end

  # Still in the nursery, which is somewhere seedlings are raised before they go out: it has no climate of its own to show.
  def in_nursery?
    garden.nursery?
  end

  # A name for it with its variety in brackets after, when it has one: "tomato (Brandywine)".
  def with_variety(name)
    variety ? "#{name} (#{variety})" : name
  end

  def weather_located?
    latitude.present? && longitude.present?
  end

  # How much frost the planting takes, and whose word that is: [source, level], with the source :planting, :seed, :crop
  # or :parent_crop. The planting's own say comes first, then its seed's, then its crop's, then its crop's parents'.
  # Nil when none of them knows.
  def hardiness_found
    own = { planting: hardiness, seed: parent_seed&.hardiness }.find { |_source, level| Hardiness::LEVELS.include?(level) }
    return own if own

    found, level = crop.hardiness_found
    [found == crop ? :crop : :parent_crop, level] if found
  end

  # The weather isn't here yet but will be: this is a planting the daily update collects weather for.
  def weather_pending?
    self.class.weather_tracked.exists?(id)
  end

  # The day this planting is due, from its crop's expected lifespan, or failing that how long its crop's plantings run
  # to their last harvest, or the middle of EcoCrop's crop cycle: whatever we know, so the weather can be shown that
  # far ahead. Nil when we know none of them.
  def weather_due_on
    days = weather_horizon_days
    planted_at + days.to_i if planted_at.present? && days
  end

  # Left behind: not finished or failed, and more than a year past its due day, so nobody is looking after it and nobody
  # said it was over. It is treated as having finished on its due day, for its weather and frost. False when we can't say
  # when it was due, because then we can't tell a long-lived planting from an abandoned one. See ADR 4.
  def abandoned?(today = Time.zone.today)
    return false if finished? || failed?

    due = weather_due_on
    due.present? && due + ABANDONED_AFTER_DAYS < today
  end

  # The weather this planting grew through, day by day: the readings for its garden's grid cell, for the last year of
  # its life to date, up to today while it is still growing, even past its due date. Empty when the garden has no location.
  def weather_readings
    return WeatherReading.none unless weather_located? && planted_at.present?

    weather_cell_readings.between(weather_first_day, weather_last_day).order(:date)
  end

  # The last day of weather so far: today for a planting still growing, the day it finished for one that has, and for one
  # that failed or was abandoned, the day it was due if that has passed, as we stop following them.
  def weather_last_day(today = Time.zone.today)
    return [finished_at, today].min if finished_at
    return weather_due_on if abandoned?(today)

    failed? ? [weather_due_on, today].compact.min : today
  end

  # The first day of weather to show: the day it was planted, or a year before the last day, for one planted longer ago.
  def weather_first_day(today = Time.zone.today)
    [planted_at, weather_last_day(today) - WEATHER_WINDOW_DAYS].max
  end

  # The last day on the weather charts' axis: the last day of weather so far, or the day it is due, if later.
  def weather_axis_last_day(today = Time.zone.today)
    [weather_due_on, weather_last_day(today)].compact.max
  end

  # For a planting still growing: the weather the rest of its life will probably bring, as the readings
  # for the same days a year earlier, moved forward a year. A prediction, not an observation. `after` is the
  # newest day already observed, when the caller has it, and `through` the last day to expect, by default the day it is due.
  def expected_weather_readings(after: weather_readings.maximum(:date), through: weather_due_on)
    return [] if abandoned?

    projected_weather_readings(after:, through:)
  end

  def nearby_same_crop
    return @nearby_same_crop if defined?(@nearby_same_crop)

    @nearby_same_crop = if location.blank? || latitude.blank? || longitude.blank?
                          Planting.none
                        else
                          # latitude, longitude = Geocoder.coordinates(location, params: { limit: 1 })
                          Planting.joins(:garden)
                            .where(crop:)
                            .located
                            .where('gardens.latitude < ? AND gardens.latitude > ?',
                                   latitude + 10, latitude - 10)
                        end
  end

  # How many plantings are growing in each of the gardens, by garden id.
  def self.growing_counts_by_garden(garden_ids)
    current.where(garden_id: garden_ids).group(:garden_id).count
  end

  def self.homepage_records(limit)
    recent.one_per_owner.limit(limit)
  end

  # The weather of the same days a year earlier, moved forward a year, for the days after `after` through `through`. It
  # doesn't ask whether the planting is abandoned, as that depends on when it is due, which depends on its predicted finish,
  # which depends on the heat these readings give.
  def projected_weather_readings(after:, through:)
    return [] if finished? || failed? || through.nil? || !weather_located?

    from = (after || (weather_first_day - 1)) + 1
    return [] if from > through

    weather_cell_readings.select(*WeatherReading::CHARTED).between(from.prev_year, through.prev_year).order(:date).map do |reading|
      reading.tap do
        reading.date = reading.date.next_year
        reading.readonly!
      end
    end
  end

  # Daily weather for the grid cell this planting's garden is in.
  def weather_cell_readings
    WeatherReading.at(*weather_cell)
  end

  private

  def prediction_inputs_changed?
    (saved_changes.keys & PREDICTION_INPUTS).any?
  end

  def refresh_predictions_later
    RefreshPlantingPredictionsJob.perform_later(self)
  end

  # How many days the planting is expected to last, for working out when it is due.
  def weather_horizon_days
    return @weather_horizon_days if defined?(@weather_horizon_days)

    last_harvest = crop.median_days_to_last_harvest if crop.annual?
    @weather_horizon_days = [expected_lifespan, last_harvest, ecocrop_cycle_days].find { |days| days&.positive? }
  end

  # The middle of the crop cycle EcoCrop gives, in days.
  def ecocrop_cycle_days
    data = crop.ecocrop_data
    ((data.gmin + data.gmax) / 2.0).round if data&.gmin&.positive? && data.gmax&.positive?
  end

  # Copied from the packet when the planting is made, as the packet may be
  # edited or thrown away later.
  def assign_short_code
    self.short_code ||= self.class.generate_short_code(owner)
  end

  def remember_seed_plant_before
    self.seed_plant_before ||= parent_seed&.plant_before
  end

  # Keep the variety even if the packet is later edited or removed. A variety
  # supplied for the planting takes precedence over the packet's default.
  def copy_seed_variety
    self.variety ||= parent_seed&.variety.presence
  end

  def cannot_be_finished_and_failed
    errors.add(:failed, :failed_and_finished) if finished && failed
  end

  # check that any finished_at date occurs after planted_at
  def finished_must_be_after_planted
    return unless planted_at && finished_at # only check if we have both

    errors.add(:finished_at, :finished_after_planted) unless planted_at < finished_at
  end

  # A packet of a variety (Brandywine) makes this a planting of that variety, not of the crop it was filed under (Tomato).
  def follow_parent_seed_variety
    self.crop = parent_seed.crop if parent_seed&.crop&.parent_id == crop_id
  end

  def owner_must_match_garden_owner
    return if garden.blank? # reported by the garden presence validation
    return if owner == garden.owner || garden.garden_collaborators.where(member_id: owner).any?

    errors.add(:owner, :same_owner_required)
  end

  # Keeps one Plant per plant this planting has, so the layout grid has that
  # many circles to place. Growing the number adds unplaced plants; shrinking it
  # takes the unplaced ones away first, so what is already arranged on the bed
  # is left alone for as long as possible.
  def sync_plants
    wanted = plant_count
    have = plants.count
    return if have == wanted
    return add_plants(wanted - have) if have < wanted

    remove_plants(have - wanted)
  end

  # One insert rather than a save each: a planting of a hundred seedlings is a
  # row per plant.
  def add_plants(count)
    now = Time.current
    Plant.insert_all(Array.new(count) { { planting_id: id, created_at: now, updated_at: now } }) # rubocop:disable Rails/SkipsModelValidations
  end

  # Unplaced plants go first, so what is already arranged on the bed survives
  # as long as possible; only then does it start lifting placed ones.
  def remove_plants(count)
    surplus = plants.unplaced.order(id: :desc).limit(count).ids
    surplus += plants.placed.order(id: :desc).limit(count - surplus.size).ids if surplus.size < count
    Plant.where(id: surplus).delete_all
  end

  def alternate_name_must_belong_to_crop
    return if alternate_name.blank? || alternate_name.crop_id == crop_id

    errors.add(:alternate_name, :invalid)
  end
end
