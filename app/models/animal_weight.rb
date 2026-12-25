# frozen_string_literal: true

# One weighing of an animal: the day, and what it weighed as it was written down. Together they are a
# series to chart.
class AnimalWeight < ApplicationRecord
  UNITS = %w(kg g lb oz).freeze
  # Harvests' units, with grams for the smaller animals.
  KG_PER_UNIT = Harvest::KG_PER_WEIGHT_UNIT.merge('g' => BigDecimal('0.001')).freeze
  MAX_QUANTITY = 100_000

  belongs_to :domesticated_animal, inverse_of: :weights

  scope :chronological, -> { order(:weighed_on) }

  before_validation :set_si_weight

  validates :weighed_on, presence: true
  validates :weight_quantity, numericality: { greater_than: 0, less_than: MAX_QUANTITY }
  validates :weight_unit, inclusion: { in: UNITS }
  validates :weighed_on, uniqueness: { scope: :domesticated_animal_id }
  validate :not_weighed_in_the_future

  # What it weighed in another unit, to two places.
  def weight_in(unit)
    (si_weight / KG_PER_UNIT.fetch(unit)).round(2)
  end

  private

  def set_si_weight
    return unless weight_quantity && UNITS.include?(weight_unit)

    self.si_weight = (weight_quantity * KG_PER_UNIT.fetch(weight_unit)).round(4)
  end

  def not_weighed_in_the_future
    errors.add(:weighed_on, :in_the_future) if weighed_on && weighed_on > Time.zone.today
  end
end
