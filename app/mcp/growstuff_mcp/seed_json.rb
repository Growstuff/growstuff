# frozen_string_literal: true

module GrowstuffMcp
  # How a seed packet is described to the assistant.
  module SeedJson
    def self.call(seed)
      {
        id:           seed.id,
        crop:         { id: seed.crop_id, name: seed.crop.name },
        variety:      seed.variety.presence,
        description:  seed.description.presence,
        quantity:     seed.quantity,
        plant_before: seed.plant_before&.iso8601,
        source:       seed.source.presence,
        brand:        seed.brand.presence,
        url:          Rails.application.routes.url_helpers.seed_url(seed, host: Rails.configuration.x.api_base_url)
      }.compact
    end
  end
end
