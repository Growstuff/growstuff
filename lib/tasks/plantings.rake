# frozen_string_literal: true

namespace :plantings do
  desc 'Backfill missing planting short codes'
  task backfill_short_codes: :environment do
    count = 0

    Planting.where(short_code: [nil, '']).find_each do |planting|
      planting.with_lock do
        next if planting.short_code.present?

        # Older plantings may not satisfy today's validations. Only change the
        # code and timestamp, invalidating cached cards without other callbacks.
        planting.update_columns(short_code: Planting.generate_short_code(planting.owner), updated_at: Time.current)
        count += 1
      end
    end

    puts "Backfilled short codes for #{count} plantings."
  end

  desc 'Work out the predicted dates of every planting that has none yet'
  task backfill_predictions: :environment do
    scope = Planting.where.not(planted_at: nil).where(first_harvest_predicted_at: nil, last_harvest_predicted_at: nil, finish_predicted_at: nil)
    count = 0
    scope.find_each do |planting|
      PlantingPredictions.refresh(planting)
      count += 1
    end
    puts "Worked out predictions for #{count} plantings."
  end
end
