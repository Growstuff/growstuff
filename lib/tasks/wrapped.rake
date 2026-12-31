# frozen_string_literal: true

namespace :wrapped do
  desc "Build every active member's year in the garden for an edition, such as calendar-2026 or matariki-2027 " \
       "(default: this calendar year), and tell those not told yet that theirs is ready. Building again replaces them."
  task :build, [:edition] => :environment do |_task, args|
    edition = args[:edition].presence || "calendar-#{Time.zone.today.year}"
    builder = YearSummaryBuilder.new(edition, progress: method(:puts))
    puts "Built #{builder.build_all} summaries for #{edition}"
    puts "Told #{builder.notify_all} members theirs is ready"
  end
end
