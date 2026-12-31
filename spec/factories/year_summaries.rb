# frozen_string_literal: true

FactoryBot.define do
  factory :year_summary do
    member
    edition { 'calendar-2026' }
    period_start { Date.new(2026, 1, 1) }
    period_end { Date.new(2026, 12, 31) }
    generated_at { Time.zone.local(2026, 12, 15) }
    gardener_type { 'steady_gardener' }
    stats { {} }
  end
end
