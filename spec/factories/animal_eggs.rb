# frozen_string_literal: true

FactoryBot.define do
  factory :animal_egg do
    domesticated_animal { association :domesticated_animal, category: 'chicken', lays_eggs: true }
    laid_on { Date.new(2026, 11, 1) }
    quantity { 1 }
  end
end
