# frozen_string_literal: true

require 'rails_helper'

describe PlantingPreloader do
  let(:owner) { create(:member) }
  let(:garden) { owner.gardens.first.tap { |garden| garden.update_columns(latitude: -41.29, longitude: 174.78) } } # rubocop:disable Rails/SkipsModelValidations
  let(:today) { Time.zone.today }

  # A planting of a crop of its own, which EcoCrop knows by its scientific name to need 30 degree days, with a photo of the crop.
  def add_planting(name)
    crop = create(:crop, name:)
    crop.scientific_names.create!(name: "Plantus #{name}", creator: owner)
    create(:ecocrop_data, scientificname: "Plantus #{name}", tmin: 10, topmn: 20, topmx: 30, gmin: 2, gmax: 60)
    create(:planting, crop:, owner:, garden:, finished: true).photos << create(:photo, owner:)
    create(:planting, crop:, owner:, garden:, planted_at: today - 20)
  end

  def load_plantings
    described_class.load(Planting.current.where(owner:))
  end

  # Uses everything it preloads, and returns how many queries that took.
  def count_queries(&)
    count = 0
    ActiveSupport::Notifications.subscribed(->(*, payload) { count += 1 unless payload[:name] == 'SCHEMA' }, 'sql.active_record', &)
    count
  end

  before do
    allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::NullStore.new)
    (0..20).each { |days| create(:weather_reading, date: today - days, temp_max_c: 22.0, temp_min_c: 12.0) }
    add_planting('kale')
  end

  it 'predicts the harvest a planting predicts for itself' do
    expect(load_plantings.map(&:first_harvest_predicted_at)).to eq Planting.current.where(owner:).map(&:first_harvest_predicted_at)
  end

  it 'finds a harvest to predict' do
    expect(load_plantings.first.first_harvest_predicted_at).to eq today - 16
  end

  it 'finds the photo a planting finds for itself' do
    expect(load_plantings.map(&:thumbnail_url)).to eq Planting.current.where(owner:).map(&:thumbnail_url)
  end

  it 'takes no more queries for more plantings' do
    use = -> { load_plantings.each { |planting| [planting.harvest_time?, planting.percentage_grown, planting.thumbnail_url] } }
    one = count_queries(&use)
    %w(leek pea).each { |name| add_planting(name) }
    expect(count_queries(&use)).to eq one
  end
end
