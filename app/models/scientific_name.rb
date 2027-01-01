# frozen_string_literal: true

class ScientificName < ApplicationRecord
  # Only crop search reads it (see SearchCrops).
  self.ignored_columns += %w(normalised_name)

  belongs_to :crop
  belongs_to :creator, -> { with_discarded }, class_name: 'Member', inverse_of: :created_scientific_names
  validates :name, presence: true
  validates :crop, presence: true

  def to_s
    name
  end
end
