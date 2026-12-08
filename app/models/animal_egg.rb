# frozen_string_literal: true

# The eggs an animal laid on one day. Birds lay at most about one a day, so the most it takes is generous.
class AnimalEgg < ApplicationRecord
  MAX_QUANTITY = 12

  belongs_to :domesticated_animal, inverse_of: :eggs

  scope :chronological, -> { order(:laid_on) }

  validates :laid_on, presence: true
  validates :laid_on, uniqueness: { scope: :domesticated_animal_id }
  validates :quantity, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: MAX_QUANTITY }
  validate :not_laid_in_the_future

  private

  def not_laid_in_the_future
    errors.add(:laid_on, :in_the_future) if laid_on && laid_on > Time.zone.today
  end
end
