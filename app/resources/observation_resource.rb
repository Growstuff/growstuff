# frozen_string_literal: true

# Something noticed about a planting. Only the MCP tools use this: it has no endpoint in the v1 API.
class ObservationResource < ApplicationResource
  self.model = Observation
  self.endpoint = nil

  attribute :kind, :string
  attribute :observed_at, :datetime
  attribute :description, :string

  attribute :planting_id, :integer, readable: false

  belongs_to :planting

  private

  def assign_writer(observation)
    observation.author = context.current_user
  end
end
