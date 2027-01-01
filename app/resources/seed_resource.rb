# frozen_string_literal: true

class SeedResource < ApplicationResource
  self.model = Seed

  attribute :description, :string
  attribute :variety, :string
  attribute :brand, :string
  attribute :source, :string
  attribute :quantity, :integer
  attribute :plant_before, :date
  attribute :tradable_to, :string
  attribute :days_until_maturity_min, :integer
  attribute :days_until_maturity_max, :integer
  attribute :organic, :string
  attribute :gmo, :string
  attribute :heirloom, :string

  attribute :crop_id, :integer, readable: false

  # What a program read on the packet, for the owner to accept on the seed's page: { facts: {}, by: '' }. Written by
  # the script, which an admin runs. Not readable, as nobody has checked it.
  attribute :suggestions, :hash, readable: false, filterable: false, sortable: false
  before_save do |record|
    if written?(record) && record.suggestions_changed?
      context.authorize!(:manage, record)
      record.suggestions = SeedSuggestions.clean(record.suggestions, record)
    end
  end
  after_save do |record|
    SeedSuggestions.new(record).notify if written?(record) && record.saved_change_to_suggestions?
  end

  # Those with a packet to read for suggestions: what the script reads.
  filter :needs_suggestions, :boolean do
    eq { |scope, value| value ? scope.merge(Seed.awaiting_suggestions) : scope }
  end

  # Where to work out the sowing months for. Members' whereabouts are not in the API, so only an admin is shown it.
  attribute :owner_area, :hash, readable: :admin?, writable: false, filterable: false, sortable: false do
    GrowingArea.new(@object.owner).as_json
  end

  belongs_to :crop
  owned
  photos_of 'Seed'

  def admin?
    context.can?(:manage, Seed)
  end
end
