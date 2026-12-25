# frozen_string_literal: true

FactoryBot.define do
  factory :animal_weight do
    domesticated_animal
    weighed_on { Date.new(2026, 11, 1) }
    weight_quantity { 2.5 }
    weight_unit { 'kg' }
  end
end
