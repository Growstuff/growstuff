# frozen_string_literal: true

namespace :notifications do
  desc "Move notifications sent as messages to the bell and out of the inbox. Safe to stop and run again."
  task move_to_noticed: :environment do
    batch = ENV.fetch('BATCH_SIZE', LegacyNotificationMover::BATCH_SIZE).to_i
    total = LegacyNotificationMover.new(batch_size: batch).run
    puts "Done: #{total} notifications moved"
  end
end
