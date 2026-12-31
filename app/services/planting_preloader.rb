# frozen_string_literal: true

# Loads what a list of plantings needs to be shown with its photos and predicted harvests, in a few queries for the whole
# list instead of several for each planting: their crops' EcoCrop records, the crops' best photos and the weather.
class PlantingPreloader
  # What to include when the plantings are loaded.
  INCLUDES = [:garden, :photos, { crop: [:ecocrop_record, :scientific_names, { parent: %i(ecocrop_record scientific_names) }] }].freeze

  # plantings: an unloaded relation. Returns them as an array.
  def self.load(plantings)
    new(plantings.includes(INCLUDES).to_a).load
  end

  def initialize(plantings)
    @plantings = plantings
  end

  def load
    crops = @plantings.map(&:crop)
    EcocropData.preload_for((crops + crops.filter_map(&:parent)).uniq)
    preload_crop_photos
    weather_days = WeatherDays.new(@plantings)
    @plantings.each { |planting| planting.weather_days = weather_days }
  end

  private

  # A planting without a photo is shown with its crop's.
  def preload_crop_photos
    crops = @plantings.select { |planting| planting.photos.empty? }.map(&:crop)
    return if crops.empty?

    photos = best_photos(crops)
    crops.each { |crop| crop.default_photo = photos[crop.id] }
  end

  # { crop id => the photo Crop#default_photo would find }
  def best_photos(crops)
    Photo.joins(:photo_associations).where(photo_associations: { crop_id: crops.map(&:id).uniq })
      .where.not(id: PhotoAssociation.of_packets.select(:photo_id))
      .select('DISTINCT ON (photo_associations.crop_id) photos.*, photo_associations.crop_id AS pictured_crop_id')
      .reorder('photo_associations.crop_id', likes_count: :desc, created_at: :desc).index_by(&:pictured_crop_id)
  end
end
