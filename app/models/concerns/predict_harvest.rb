# frozen_string_literal: true

module PredictHarvest
  extend ActiveSupport::Concern

  included do
    # dates
    def first_harvest_date
      return @first_harvest_date if defined?(@first_harvest_date)

      @first_harvest_date = harvests_with_dates.minimum(:harvested_at)
    end

    def last_harvest_date
      return @last_harvest_date if defined?(@last_harvest_date)

      @last_harvest_date = harvests_with_dates.maximum(:harvested_at)
    end

    # Days from planting to when the first harvest is expected, if it is.
    def predicted_days_to_first_harvest
      (first_harvest_predicted_at.to_date - planted_at.to_date).to_i if first_harvest_predicted_at
    end

    # actions
    def update_harvest_days!
      days_to_first_harvest = nil
      days_to_last_harvest = nil
      if planted_at.present? && harvests_with_dates.size.positive?
        days_to_first_harvest = (first_harvest_date - planted_at).to_i
        days_to_last_harvest = (last_harvest_date - planted_at).to_i if finished?
      end
      update(days_to_first_harvest:, days_to_last_harvest:)
    end

    # status
    def harvest_time?
      return false if crop.perennial || finished || failed

      # We have harvests but haven't finished
      harvests.size.positive? ||

        # or, we don't have harvests, but we predict we should by now
        (first_harvest_predicted_at.present? &&
          harvests.empty? &&
          first_harvest_predicted_at < Time.zone.today)
    end

    def before_harvest_time?
      first_harvest_predicted_at.present? &&
        harvests.empty? &&
        first_harvest_predicted_at > Time.zone.today
    end

    def harvest_in_next_week?
      first_harvest_predicted_at.present? &&
        harvests.empty? &&
        first_harvest_predicted_at >= Time.zone.today &&
        first_harvest_predicted_at <= Time.zone.today + 7.days
    end

    def harvest_months
      Rails.cache.fetch("#{cache_key_with_version}/harvest_months", expires_in: 5.minutes) do
        neighbours_for_harvest_predictions.where.not(harvested_at: nil)
          .group("extract(MONTH from harvested_at)::int")
          .count
      end
    end

    def neighbours_for_harvest_predictions
      @neighbours_for_harvest_predictions ||= begin
        # use this planting's harvest if any
        if harvests.size.positive?
          harvests
        # otherwise use nearby plantings
        elsif location
          Harvest.where(planting: nearby_same_crop.has_harvests)
              .where.not(planting_id: nil)
        else
          Harvest.none
        end
      end
    end

    # The growing degree days this planting has had, from the day it was planted to its last day of weather so far,
    # or nil for a perennial, which isn't grown to a harvest by heat, or when it has no planting date, no place
    # for the weather, no temperatures were collected for its days, or it hasn't been planted yet. A cold season adds
    # up to a low number, but missing weather isn't zero.
    def heat_so_far
      return if crop.perennial || planted_at.blank? || !weather_located? || planned?

      readings = weather_cell_readings.select(*WeatherReading::CHARTED).between(planted_at, weather_last_day)
                                      .select { |reading| reading.temp_max_c && reading.temp_min_c }
      GrowingDegreeDays.new(base: heat_base).total(readings).round if readings.any?
    end

    # The growing degree days the crop needs to a first harvest: the figure a wrangler set, else EcoCrop's, else nil.
    def heat_needed
      (crop.growing_degree_days_figure || crop.ecocrop_heat_data&.first_harvest_degree_days)&.round
    end

    private

    def harvests_with_dates
      harvests.where.not(harvested_at: nil)
    end

    # The temperature below which this crop barely grows.
    def heat_base
      crop.ecocrop_heat_data&.tmin || CropDuration::DEFAULT_BASE
    end
  end
end
