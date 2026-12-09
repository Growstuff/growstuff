# frozen_string_literal: true

namespace :messages do
  desc "Move private messages from Mailboxer to conversations, after notifications:move_to_noticed. Safe to stop and run again."
  task move_to_conversations: :environment do
    batch = ENV.fetch('BATCH_SIZE', LegacyMessageMover::BATCH_SIZE).to_i
    total = LegacyMessageMover.new(batch_size: batch).run
    puts "Done: #{total} conversations moved"
  end
end
