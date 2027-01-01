# frozen_string_literal: true

class Member < ApplicationRecord
  include Discard::Model

  # A deleted or banned member is left out unless they are asked for, with with_discarded. What others still see of
  # them, such as a comment, asks for them in its belongs_to, and shows who it was with MembersHelper.
  default_scope { kept }

  include Flipper::Identifier

  include Geocodable
  include MemberFlickr

  extend FriendlyId

  friendly_id :login_name, use: %i(slugged finders)

  #
  # Relationships
  has_many :posts, foreign_key: 'author_id', dependent: :destroy, inverse_of: :author
  has_many :comments, foreign_key: 'author_id', dependent: :destroy, inverse_of: :author
  has_many :observations, foreign_key: 'author_id', dependent: :destroy, inverse_of: :author
  has_many :day_updates, foreign_key: 'owner_id', dependent: :destroy, inverse_of: :owner
  has_many :forums, foreign_key: 'owner_id', dependent: :nullify, inverse_of: :owner
  has_many :gardens, foreign_key: 'owner_id', dependent: :destroy, inverse_of: :owner
  has_one :stall, dependent: :destroy
  has_many :claims, dependent: :destroy
  # Where they raise seedlings before planting them out.
  has_one :nursery, -> { nurseries }, class_name: 'Garden', foreign_key: 'owner_id', dependent: nil, inverse_of: :owner
  has_many :garden_collaborators, dependent: :destroy
  has_many :collaborating_gardens, through: :garden_collaborators, source: :garden
  has_many :plantings, foreign_key: 'owner_id', dependent: :destroy, inverse_of: :owner
  has_many :seeds, foreign_key: 'owner_id', dependent: :destroy, inverse_of: :owner
  has_many :harvests, foreign_key: 'owner_id', dependent: :destroy, inverse_of: :owner
  has_many :jobs, foreign_key: 'owner_id', dependent: :destroy, inverse_of: :owner
  has_many :domesticated_animals, foreign_key: 'owner_id', dependent: :destroy, inverse_of: :owner
  has_and_belongs_to_many :roles
  has_many :notifications, as: :recipient, class_name: 'Noticed::Notification', dependent: :destroy
  has_many :conversation_participants, dependent: :destroy
  has_many :conversations, through: :conversation_participants
  has_many :authentications, dependent: :destroy
  has_many :account_deletion_confirmations, dependent: :delete_all
  has_one :api_token, -> { where(provider: 'api') }, class_name: 'Authentication', dependent: :destroy
  # Apps they have connected with OAuth, such as an AI assistant. See config/initializers/doorkeeper.rb.
  has_many :oauth_access_grants, class_name: 'Doorkeeper::AccessGrant', foreign_key: :resource_owner_id,
                                 inverse_of: false, dependent: :delete_all
  has_many :oauth_access_tokens, class_name: 'Doorkeeper::AccessToken', foreign_key: :resource_owner_id,
                                 inverse_of: false, dependent: :delete_all
  after_discard :disconnect_apps

  def api_token?
    api_token.present?
  end

  # The member whose API token this is, if they may still use it. Used by the v1 API and the MCP endpoint.
  def self.for_api_token(token)
    return if token.blank?

    member = Authentication.find_by(token: token, provider: 'api')&.member
    member unless member&.banned?
  end

  def regenerate_api_token
    destroy_api_token
    create_api_token(
      provider: 'api',
      uid:      id,
      token:    SecureRandom.hex(16)
    )
  end

  def destroy_api_token
    api_token.destroy if api_token?
  end

  def connected_apps
    Doorkeeper::Application.authorized_for(self).order(:name)
  end

  def disconnect_apps
    oauth_access_grants.delete_all
    oauth_access_tokens.delete_all
  end

  has_many :photos, inverse_of: :owner
  has_many :likes, dependent: :destroy

  #
  # Following other members
  has_many :follows, class_name: "Follow", foreign_key: "follower_id", dependent: :destroy,
                     inverse_of: :follower
  has_many :inverse_follows, class_name: "Follow", foreign_key: "followed_id",
                             dependent: :destroy, inverse_of: :followed
  has_many :followed, through: :follows
  has_many :followers, through: :inverse_follows, source: :follower

  # Crops they have said they don't want suggested
  has_many :crop_dismissals, dependent: :destroy
  has_many :dismissed_crops, through: :crop_dismissals, source: :crop
  has_many :member_dismissals, dependent: :destroy
  has_many :job_idea_dismissals, dependent: :destroy

  #
  # Blocking other members
  has_many :blocks, class_name: "Block", foreign_key: "blocker_id", dependent: :destroy,
                    inverse_of: :blocker
  has_many :inverse_blocks, class_name: "Block", foreign_key: "blocked_id",
                            dependent: :destroy, inverse_of: :blocked
  has_many :blocked_members, through: :blocks, source: :blocked
  has_many :blockers, through: :inverse_blocks, source: :blocker

  #
  # Global data records this member created
  has_many :requested_crops, class_name: 'Crop', foreign_key: 'requester_id', dependent: :nullify,
                             inverse_of: :requester
  has_many :created_crops, class_name: 'Crop', foreign_key: 'creator_id', dependent: :nullify,
                           inverse_of: :creator
  has_many :created_alternate_names, class_name: 'AlternateName', foreign_key: 'creator_id', inverse_of: :creator
  has_many :created_scientific_names, class_name: 'ScientificName', foreign_key: 'creator_id', inverse_of: :creator
  has_many :created_crop_job_templates, class_name: 'CropJobTemplate', foreign_key: 'creator_id', dependent: :nullify,
                                        inverse_of: :creator

  #
  # Scopes
  scope :confirmed, -> { where.not(confirmed_at: nil) }
  scope :located, -> { where.not(location: '').where.not(latitude: nil).where.not(longitude: nil) }
  scope :recently_signed_in, -> { reorder(updated_at: :desc) }
  scope :recently_joined, -> { reorder(confirmed_at: :desc) }
  scope :has_plantings, -> { joins(:plantings).group("members.id") }
  scope :with_email, -> { where.not(email: nil) }
  scope :wants_reminders, -> { with_email.where(send_planting_reminder: true) }
  scope :wants_harvest_reminders, -> { with_email.where(send_harvest_reminder: true) }

  # Include default devise modules. Others available are:
  # :token_authenticatable, :confirmable,
  # :lockable, :timeoutable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :trackable, :validatable,
         :confirmable, :lockable, :timeoutable, :omniauthable,
         omniauth_providers: Authentication::SIGN_IN_PROVIDERS.keys.map(&:to_sym)

  # A form's empty email field arrives as "", but only NULL may repeat in the unique index.
  normalizes :email, with: ->(email) { email.strip.presence }

  # Set while signing someone up through a provider that gave us no email.
  attr_accessor :email_optional

  # Older OAuth signups have the username setting but no explicit password flag.
  def usable_password?
    settings.fetch('password_set') { email.present? || !username_step? }
  end

  def password_to_change_email?
    email.present? && usable_password?
  end

  def remember_password_set
    self.settings = settings.merge('password_set' => true)
  end

  # Devise's validatable asks this before insisting on an email.
  def email_required?
    !(email_optional || authentications.exists?(provider: Authentication::EMAIL_OPTIONAL_PROVIDERS))
  end

  # discarded (deleted) member cannot log in
  def active_for_authentication?
    super && !discarded?
  end

  # When they first opened a feature, from settings['features_seen'], or nil.
  def feature_first_seen_at(feature)
    seen = settings.dig('features_seen', feature.to_s)
    Time.zone.parse(seen) if seen
  end

  # Records the first time only; later visits leave it alone.
  def feature_seen!(feature)
    return if feature_first_seen_at(feature)

    seen = settings.fetch('features_seen', {}).merge(feature.to_s => Time.current.iso8601)
    update_column(:settings, settings.merge('features_seen' => seen)) # rubocop:disable Rails/SkipsModelValidations
  end

  # Whether they've said they don't want a nursery, so we stop asking. Having
  # one trumps it.
  # The member's active annual plantings with a predictable finish, grouped by
  # how they are getting on: { super_late:, late:, harvesting:, others: }.
  def plantings_by_progress
    grouped = plantings.active.annual.select(&:finish_is_predicatable?).group_by(&:progress_state)
    { super_late: grouped.fetch(:super_late, []), late: grouped.fetch(:late, []),
      harvesting: grouped.fetch(:harvesting, []), others: grouped.fetch(:growing, []) }
  end

  def nursery_declined?
    settings['nursery_declined'] == true && nursery.nil?
  end

  def decline_nursery!
    update_column(:settings, settings.merge('nursery_declined' => true)) # rubocop:disable Rails/SkipsModelValidations
  end

  def accept_nursery!
    update_column(:settings, settings.except('nursery_declined')) # rubocop:disable Rails/SkipsModelValidations
  end

  def animals_prompt_dismissed?
    settings['animals_prompt_dismissed'] == true
  end

  def dismiss_animals_prompt!
    update_column(:settings, settings.merge('animals_prompt_dismissed' => true)) # rubocop:disable Rails/SkipsModelValidations
  end

  AVAILABLE_LOCALES = %w[en de es fr ja zh].freeze

  store_accessor :settings, :label_width_mm, :label_height_mm

  validates :label_width_mm, :label_height_mm,
            numericality: { greater_than_or_equal_to: 12, less_than_or_equal_to: 300 }, allow_blank: true
  validates :label_width_mm, presence: true, if: -> { label_height_mm.present? }
  validates :label_height_mm, presence: true, if: -> { label_width_mm.present? }

  def locale
    settings['locale'].presence
  end

  def locale=(val)
    if val.blank?
      self.settings = (settings || {}).except('locale')
    elsif AVAILABLE_LOCALES.include?(val.to_s)
      self.settings = (settings || {}).merge('locale' => val.to_s)
    end
  end

  RESERVED_LOGIN_NAMES = %w(growstuff admin moderator staff nearby).freeze

  # set up geocoding
  geocoded_by :location

  # Virtual attribute for authenticating by either username or email
  # This is in addition to a real persisted field like 'username'
  attr_accessor :login

  #
  # Validations
  # Requires acceptance of the Terms of Service
  validates :tos_agreement, acceptance: { allow_nil: true, accept: true }
  validates :login_name,
            length:     {
              minimum: 2, maximum: 25, message: :login_name_length
            },
            exclusion:  {
              in: RESERVED_LOGIN_NAMES, message: :login_name_reserved
            },
            format:     {
              with: /\A\w+\z/, message: :login_name_format
            },
            uniqueness: {
              case_sensitive: false
            }
  validates :website_url, format: { with: %r{\Ahttps?://}, message: :url_format }, allow_blank: true
  validates :other_url, format: { with: %r{\Ahttps?://}, message: :url_format }, allow_blank: true
  validates :instagram_handle, :facebook_handle, :bluesky_handle,
            format: { without: %r{\Ahttps?://|/}, message: :handle_format }, allow_blank: true
  validates :locale, inclusion: { in: AVAILABLE_LOCALES }, allow_blank: true

  #
  # Triggers
  after_validation :geocode
  after_validation :empty_unwanted_geocodes
  before_update :remember_password_set, if: :will_save_change_to_encrypted_password?
  # Ask for the climate of the place they have said they are, to be fetched before others.
  after_save :request_climate, if: -> { saved_change_to_latitude? || saved_change_to_longitude? }

  # Give each new member a default garden
  # we use find_or_create to avoid accidentally creating a second one,
  # which can happen sometimes especially with FactoryBot associations
  after_create { |member| Garden.create(name: "Garden", owner_id: member.id) }

  # Their stall, made the first time they open it.
  def stall!
    stall || create_stall!
  end

  # Their nursery, made the first time it's wanted, as most members never need
  # one. The member may already have a garden called "Nursery", and garden names
  # are unique per member, so ours is numbered until it's free.
  def nursery!
    return nursery if nursery

    base = I18n.t('gardens.nursery_name')
    taken = gardens.pluck(:name)
    name = taken.include?(base) ? "#{base} #{(2..).find { |n| taken.exclude?("#{base} #{n}") }}" : base
    accept_nursery!
    create_nursery!(name:)
  end

  # allow login via either login_name or email address
  def self.find_first_by_auth_conditions(warden_conditions)
    conditions = warden_conditions.dup
    login = conditions.delete(:login)
    # Those who can't sign in any more are found too, so that Devise can say why.
    return with_discarded.where(conditions).login_name_or_email(login).first if login

    with_discarded.find_by(conditions)
  end

  def to_s
    discarded? ? 'deleted' : login_name
  end

  def to_param
    slug
  end

  def role?(role_sym)
    roles.any? { |r| r.name.gsub(/\s+/, "_").underscore.to_sym == role_sym }
  end

  # Removing it would leave them with no way to sign in: no email to reset a
  # password by, and no other provider.
  # The home page's to-do list: a name we suggested and they haven't confirmed,
  # no email (until they decline), and an email we haven't had confirmed.
  def username_unconfirmed?
    settings['username'] == 'unconfirmed'
  end

  def confirm_username!
    update_column(:settings, settings.merge('username' => 'confirmed')) # rubocop:disable Rails/SkipsModelValidations
  end

  def email_declined?
    settings['email_declined'] == true
  end

  def decline_email!
    update_column(:settings, settings.merge('email_declined' => true)) # rubocop:disable Rails/SkipsModelValidations
  end

  def email_missing?
    email.blank? && unconfirmed_email.blank?
  end

  def email_unconfirmed?
    unconfirmed_email.present? || (email.present? && !confirmed?)
  end

  # Members who joined through a provider have a name to confirm, and anyone
  # without an email has the question of whether to add one.
  def username_step?
    settings.key?('username')
  end

  def email_step?
    email_missing?
  end

  # Confirming an email is a step for everyone who hasn't said no to having
  # one: still to come before they've added it, and done once it's confirmed.
  def confirm_email_step?
    !email_declined? && (email_missing? || email_unconfirmed? || username_step?)
  end

  def email_confirmed_step?
    email.present? && !email_unconfirmed?
  end

  # Every row the Get started list shows for this, finished or not.
  def setup_rows_count
    [username_step?, email_step?, confirm_email_step?].count(true)
  end

  def setup_todo_count
    [username_unconfirmed?, email_missing? && !email_declined?, email_unconfirmed?].count(true)
  end

  def setup_todo?
    setup_todo_count.positive?
  end

  # Nothing planted and no job planned yet: the first-steps list stays with
  # them until they do either.
  def first_steps_todo?
    !plantings.exists? && !jobs.exists?
  end

  def last_sign_in_method?(authentication)
    return false unless email.blank? && Authentication::EMAIL_OPTIONAL_PROVIDERS.include?(authentication.provider)

    authentications.where(provider: Authentication::EMAIL_OPTIONAL_PROVIDERS).where.not(id: authentication.id).none?
  end

  # The name of the place they garden in, as the location dialog wrote it:
  # "Wellington, Wellington Region, New Zealand" is Wellington. Nothing more
  # precise than that is ever shown.
  def location_place
    location.to_s.split(',').first.to_s.squish.presence
  end

  def located?
    location.present? && latitude.present? && longitude.present?
  end

  def request_climate
    ClimateRequest.record(Place.new(latitude, longitude)) if located?
  end

  def auth(provider)
    authentications.find_by(provider:)
  end

  # Whether they sign in with Bluesky, which is how they are known on a stall.
  def bluesky?
    authentications.any? { |authentication| authentication.provider == 'bluesky' }
  end

  # How many conversations have a message they have not read, which is the number beside their private messages.
  def unread_message_count
    @unread_message_count ||= conversation_participants.kept.unread.count
  end

  # How many lines of the notifications page are unread, which is the number on the bell.
  def unread_notification_count
    @unread_notification_count ||= NotificationGroup.unread_count(self)
  end

  # The member that what the site does by itself is put down to.
  def self.cropbot
    find_by(login_name: 'cropbot')
  end

  def self.login_name_or_email(login)
    where(["lower(login_name) = :value OR lower(email) = :value", { value: login.downcase }])
  end

  def self.case_insensitive_login_name(login)
    where(["lower(login_name) = :value", { value: login.downcase }])
  end

  # Where they say they garden, as the location dialog takes it, or nil when they haven't said.
  def located_place
    { name: location, latitude:, longitude: } if location.present? && latitude.present? && longitude.present?
  end

  # They typed a location, but it never found a place on the map.
  def location_unplaced?
    location.present? && located_place.nil?
  end

  def self.nearest_to(place, limit = 50)
    return Member.none if place.blank?

    latitude, longitude = Geocoder.coordinates(place, params: { limit: 1 })
    return Member.none unless latitude && longitude

    nearest_to_point(latitude, longitude, limit)
  end

  def self.nearest_to_point(latitude, longitude, limit = 50)
    relation = Member.kept.located.near([latitude, longitude], 1000)
    limit ? relation.limit(limit) : relation
  end

  def already_following?(member)
    follows.exists?(followed_id: member.id)
  end

  def get_follow(member)
    follows.find_by(followed_id: member.id) if already_following?(member)
  end

  def accessible_gardens
    collab_ids = GardenCollaborator.where(member_id: id).select(:garden_id)
    Garden.where(owner_id: id).or(Garden.where(id: collab_ids))
  end

  def already_blocking?(member)
    blocks.exists?(blocked_id: member.id)
  end

  def get_block(member)
    blocks.find_by(blocked_id: member.id) if already_blocking?(member)
  end

  alias_method :banned?, :discarded?

  def ban!
    discard
  end

  def update_spam_score!
    score = UserBehaviourDetectionService.score_for(self)
    update_column(:spam_score, score) # rubocop:disable Rails/SkipsModelValidations
    ban! if score >= UserBehaviourDetectionService::BAN_THRESHOLD
  end

  def has_activity?
    gardens.not_nurseries.many? ||
      plantings.exists? ||
      harvests.exists? ||
      seeds.exists? ||
      photos.exists? ||
      forums.exists? ||
      jobs.exists? ||
      posts.exists? ||
      comments.exists? ||
      requested_crops.exists? ||
      created_crops.exists? ||
      likes.exists? ||
      created_alternate_names.exists? ||
      created_scientific_names.exists? ||
      follows.exists? ||
      inverse_follows.exists? ||
      blocks.exists? ||
      inverse_blocks.exists?
  end
end
