# frozen_string_literal: true

namespace :wrapped do
  desc "Build every active member's year in the garden for an edition, such as calendar-2026 or matariki-2027 " \
       "(default: this calendar year). Building again replaces them."
  task :build, [:edition] => :environment do |_task, args|
    edition = args[:edition].presence || "calendar-#{Time.zone.today.year}"
    built = YearSummaryBuilder.new(edition, progress: method(:puts)).build_all
    puts "Built #{built} summaries for #{edition}"
  end
end
