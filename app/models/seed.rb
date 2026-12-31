# frozen_string_literal: true

class Seed < ApplicationRecord
  extend FriendlyId
  include PhotoCapable
  include Finishable
  include Ownable
  include Jobbable
  include Commentable

  friendly_id :seed_slug, use: %i(slugged finders)

  TRADABLE_TO_VALUES = %w(nowhere locally nationally internationally).freeze
  ORGANIC_VALUES = ['certified organic', 'non-certified organic', 'conventional/non-organic', 'unknown'].freeze
  GMO_VALUES = ['certified GMO-free', 'non-certified GMO-free', 'GMO', 'unknown'].freeze
  HEIRLOOM_VALUES = %w(heirloom hybrid unknown).freeze
  HARDINESS_VALUES = Hardiness::VALUES
  # What a packet says that the crop keeps the median of.
  MEDIAN_FIELDS = %w(crop_id row_spacing sow_months germination_days_min germination_days_max
                     days_until_maturity_min days_until_maturity_max hardiness).freeze
  SOURCE_VALUES = ['seed catalogue', 'retail outlet', 'seed bank or similar institution',
                   'traded from another person', 'my own seed saving', 'other/unknown'].freeze
  # A seed packet dated outside this is a typo, not a plan.
  PLANT_BEFORE_YEARS = (1900..2100)
  # Four characters to write on a packet. The first is the crop's letter, so it
  # is always a letter and O and I cannot be mistaken for 0 and 1. The other
  # three leave out the look-alikes, as plantings' codes do.
  SHORT_CODE_FORMAT = /\A[A-Z][2-9A-HJ-NP-Z]{3}\z/

  #
  # Relationships
  belongs_to :crop
  belongs_to :parent_planting, class_name: 'Planting',
                               optional: true, inverse_of: :child_seeds # parent
  has_many :stall_seeds, dependent: :destroy
  has_many :child_plantings, class_name: 'Planting',
                             foreign_key: 'parent_seed_id', dependent: :nullify,
                             inverse_of: :parent_seed # children

  # The months a form sends: a blank from its hidden field, strings, repeats, any order.
  normalizes :sow_months, with: ->(months) { Array(months).compact_blank.map(&:to_i).uniq.sort }

  #
  # Validations
  validates :crop, approved: true
  validates :crop, presence: { message: :crop_not_found }
  validates :quantity, allow_nil:    true,
                       numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :days_until_maturity_min, allow_nil:    true,
                                      numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :days_until_maturity_max, allow_nil:    true,
                                      numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :germination_days_min, allow_nil:    true,
                                   numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :germination_days_max, allow_nil:    true,
                                   numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :how_to_sow, length: { maximum: 2_000 }
  validate :sow_months_are_months

  before_validation :assign_short_code

  # What packets say about a crop is kept on the crop, and on the crop it is a variety of.
  after_commit :update_crop_medians, on: %i(create update destroy)
  validates :row_spacing, allow_nil:    true,
                          numericality: { only_integer: true, greater_than: 0 }
  validates :variety, :batch_number, :brand, :barcode, length: { maximum: 100 }
  validate :plant_before_year_is_a_year
  # Packets saved before codes existed have none, so a missing code is fine.
  validates :short_code, allow_nil: true, format: { with: SHORT_CODE_FORMAT },
                         uniqueness: { scope: :owner_id }
  validates :tradable_to, allow_blank: false,
                          inclusion:   { in: TRADABLE_TO_VALUES, message: :tradable_to_inclusion }
  validates :organic, allow_blank: false,
                      inclusion:   { in: ORGANIC_VALUES, message: :organic_inclusion }
  validates :gmo, allow_blank: false,
                  inclusion:   { in: GMO_VALUES, message: :gmo_inclusion }
  validates :heirloom, allow_blank: false,
                       inclusion:   { in: HEIRLOOM_VALUES, message: :heirloom_inclusion }
  validates :hardiness, inclusion: { in: HARDINESS_VALUES, message: :hardiness_inclusion }
  validates :source, allow_blank: true,
                     inclusion:   { in: SOURCE_VALUES, message: :source_inclusion }

  # The crop's first letter and three random characters, such as T4K9 for a
  # tomato. A crop whose name has no letter in A to Z gets a random letter. Not
  # the same as any of the owner's plantings' codes, as one search box finds both.
  def self.generate_short_code(owner: nil, crop: nil)
    letter = short_code_letter(crop)
    loop do
      code = random_short_code(letter)
      next if owner && [self, Planting].any? { |klass| klass.exists?(owner_id: owner.id, short_code: code) }

      break code
    end
  end

  def self.random_short_code(letter)
    letter + Array.new(3) { Planting::SHORT_CODE_CHARS.sample }.join
  end

  def self.short_code_letter(crop)
    I18n.transliterate(crop&.name.to_s)[/[A-Za-z]/]&.upcase || Planting::SHORT_CODE_CHARS.grep(/[A-Z]/).sample
  end

  #
  # Photos
  # The photo of one side of the packet, front or back, if there is one. When a
  # side has been photographed again, the newest photo. The older one keeps its
  # label, as it is still a photo of a packet, and not of the crop.
  def packet_photo(side)
    photo_associations.where(label: side).order(:id).last&.photo
  end

  # The photo of each side of the packet, for the sides that have one, front first.
  def packet_photos
    PhotoAssociation::LABELS['Seed'].index_with { |side| packet_photo(side) }.compact
  end

  # The text read from each side of the packet, for the sides that have any.
  def packet_texts
    packet_photos.transform_values(&:ocr_text).compact_blank
  end

  # Which side of the packet a photo of this seed is of, if it is of one. Uses
  # the loaded photo associations, so a page of photos reads them once.
  def label_of(photo)
    photo_associations.find { |association| association.photo_id == photo.id }&.label
  end

  # The packet's front, if there is a photo of it. Otherwise the most liked
  # photo that is not of the back.
  def default_photo
    packet_photo('front') || most_liked_photo
  end

  def most_liked_photo
    photos.merge(PhotoAssociation.where(label: [nil, 'front'])).order(likes_count: :desc, created_at: :desc).first
  end

  #
  # Delegations
  delegate :name, to: :crop, prefix: true
  delegate :location, :latitude, :longitude, to: :owner
  delegate :login_name, :slug, :location, to: :owner, prefix: true

  #
  # Scopes
  default_scope { joins(:owner).merge(Member.kept) } # Ensure owner exists
  scope :tradable, -> { where.not(tradable_to: 'nowhere') }
  scope :has_location, -> { joins(:owner).where.not('members.location': nil) }
  scope :recent, -> { order(created_at: :desc) }
  scope :active, -> { where('seeds.finished <> true').where('seeds.finished_at IS NULL OR seeds.finished_at < ?', Time.zone.now) }
  # The params that narrow which seeds the library shows; its other params
  # (crop, whose seeds, tab, grouping, view) are not counted as filtering.
  FILTER_PARAMS = %w(from heirloom shared planted gardener sow_month within past).freeze

  # Where seeds came from, as the filter chips name it.
  SOURCES_BY_KIND = {
    'own'       => ['my own seed saving'],
    'catalogue' => ['seed catalogue'],
    'retail'    => ['retail outlet'],
    'bank'      => ['seed bank or similar institution'],
    'traded'    => ['traded from another person']
  }.freeze
  scope :from_source, ->(kind) { where(source: SOURCES_BY_KIND.fetch(kind)) }
  scope :sown_in, ->(months) { where('seeds.sow_months && ARRAY[?]::integer[]', Array(months)) }
  scope :planted, -> { where(id: Planting.where.not(parent_seed_id: nil).select(:parent_seed_id)) }
  scope :not_planted, -> { where.not(id: planted.select(:id)) }

  # Seeds of a crop and of its varieties: choosing tomato finds Brandywine
  # tomato seeds too.
  scope :of_crop, ->(crop) { where(crop_id: Crop.where(id: crop.id).or(Crop.where(parent_id: crop.id)).select(:id)) }
  # Those with a photo of the packet to read for suggestions, which is what the script reads: the packet has not been
  # read yet, or was not fully read and has had a photo added or changed since.
  scope :awaiting_suggestions, lambda {
    photos = PhotoAssociation.of_packets
    since = photos.where('photo_associations.photographable_id = seeds.id')
      .where("photo_associations.updated_at > (seeds.suggestions ->> 'at')::timestamptz AT TIME ZONE 'UTC'")

    current.where(suggestions: nil, id: photos.select(:photographable_id))
      .or(current.where("seeds.suggestions -> 'facts_complete' = 'false'").where(since.arel.exists))
  }
  # Those with something read on the packet that their owner has not answered.
  scope :with_suggestions, -> { where("seeds.suggestions -> 'facts' <> '{}' AND seeds.suggestions -> 'answered_at' IS NULL") }
  scope :expired, -> { active.where('seeds.plant_before < ?', Time.zone.today) }

  # In the last days of a month it is already time to sow for the next one.
  SOW_NOW_NEXT_MONTH_DAYS = 10

  # The months "sow now" means: this one, and next once this one is nearly over.
  def self.sow_now_months(today = Time.zone.today)
    months = [today.month]
    months << today.next_month.month if today.day > today.end_of_month.day - SOW_NOW_NEXT_MONTH_DAYS
    months
  end

  # "Plant before" only ever means a season, not a day: seed keeps until the
  # end of the year it is dated to. So members give the year alone, and it is
  # stored as the last day of that year — the column stays a date, and the
  # `expired` scope goes on working unchanged.
  def plant_before_year
    # What was typed, when it was not a year, so the member sees their own
    # input beside the error rather than an emptied field.
    @bad_plant_before_year || plant_before&.year
  end

  def plant_before_year=(year)
    given = year.to_s.strip
    @bad_plant_before_year = nil
    if given.blank?
      self.plant_before = nil
    elsif given.match?(/\A\d{4}\z/) && PLANT_BEFORE_YEARS.cover?(given.to_i)
      self.plant_before = Date.new(given.to_i, 12, 31)
    else
      # Kept so the member sees what they typed, with the error, instead of an
      # emptied field.
      @bad_plant_before_year = given
      self.plant_before = nil
    end
  end

  def bought_from_retail?
    source == 'retail outlet'
  end

  def tradable
    tradable_to != 'nowhere'
  end

  # Whether the year to sow it by has gone.
  def past_sow_by?
    plant_before.present? && plant_before < Time.zone.today
  end

  # 'heirloom' or 'hybrid', or nil when it isn't known.
  def heirloom_kind
    heirloom unless heirloom == 'unknown'
  end

  # Suggestions are guesses for the owner to check, so the public JSON of a seed leaves them out.
  def serializable_hash(options = nil)
    super.except('suggestions')
  end

  def seed_slug
    "#{owner.login_name}-#{crop}".downcase.tr(' ', '-')
  end

  def to_s
    I18n.t('seeds.string', crop: crop.name, owner:)
  end

  # What a comment on it says it is on, and who to tell.
  def subject
    to_s
  end

  def author
    owner
  end

  def self.homepage_records(limit)
    current.tradable
           .where("plant_before IS NULL OR plant_before < ?", Time.zone.today)
           .order(created_at: :desc)
           .limit(limit)
  end

  private

  # Kept when the packet's crop is changed later, as it may already be written on the packet.
  def assign_short_code
    self.short_code ||= self.class.generate_short_code(owner:, crop:)
  end

  def update_crop_medians
    return unless destroyed? || previously_new_record? || saved_changes.keys.intersect?(MEDIAN_FIELDS)

    Crop.where(id: [crop_id, saved_change_to_crop_id&.first].compact).with_parents.find_each do |crop|
      crop.update_seed_medians
      crop.update_hardiness
    end
  end

  def sow_months_are_months
    errors.add(:sow_months, :inclusion) unless sow_months.all? { |month| (1..12).cover?(month) }
  end

  def plant_before_year_is_a_year
    return if @bad_plant_before_year.blank?

    errors.add(:plant_before_year,
               "must be a year between #{PLANT_BEFORE_YEARS.first} and #{PLANT_BEFORE_YEARS.last}")
  end
end
