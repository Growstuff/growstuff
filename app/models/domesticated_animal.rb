# frozen_string_literal: true

class DomesticatedAnimal < ApplicationRecord
  include PhotoCapable
  include Jobbable

  belongs_to :owner, class_name: 'Member', inverse_of: :domesticated_animals
  has_many :animal_tags, dependent: :delete_all
  has_many :weights, class_name: 'AnimalWeight', dependent: :delete_all, inverse_of: :domesticated_animal
  has_many :posts, through: :animal_tags, source: :taggable, source_type: 'Post'

  default_scope { joins(:owner).merge(Member.kept) }

  enum :category, %w(
    dog cat chicken turkey duck goose guinea_pig sheep horse goat pig cattle
    rabbit donkey alpaca llama quail guinea_fowl pigeon ferret other
  ).index_with(&:itself), validate: true
  enum :biological_sex, %w(female male intersex unknown).index_with(&:itself), prefix: true, validate: { allow_nil: true }
  enum :alignment, %w(
    lawful_good neutral_good chaotic_good
    lawful_neutral true_neutral chaotic_neutral
    lawful_evil neutral_evil chaotic_evil
  ).index_with(&:itself), prefix: true, validate: { allow_nil: true }

  normalizes :biological_sex, with: ->(value) { value.presence }
  normalizes :alignment, with: ->(value) { value.presence }
  # The kinds of animal that are milked.
  DAIRY_CATEGORIES = %w(goat cattle sheep).freeze
  # The kinds of animal that are kept for wool, fleece, mohair or angora.
  FIBRE_CATEGORIES = %w(sheep alpaca llama goat rabbit).freeze
  # Kept as company, not for meat.
  COMPANION_CATEGORIES = %w(dog cat).freeze

  before_validation :clear_uses_that_do_not_apply

  validates :name, :species, presence: true
  validates :name, :species, :breed, :description, length: { maximum: 255 }
  validate :death_not_before_birth

  def to_s
    name
  end

  def dairy_category?
    DAIRY_CATEGORIES.include?(category)
  end

  def meat_category?
    COMPANION_CATEGORIES.exclude?(category)
  end

  def fibre_category?
    FIBRE_CATEGORIES.include?(category)
  end

  private

  # Dairy and fibre only mean something for the kinds that are milked or shorn, and meat is not offered for
  # cats and dogs, so each is cleared for any other kind.
  def clear_uses_that_do_not_apply
    self.dairy_animal = false unless dairy_category?
    self.fibre_animal = false unless fibre_category?
    self.meat_animal = false unless meat_category?
  end

  def death_not_before_birth
    return unless date_of_birth && date_of_death && date_of_death < date_of_birth

    errors.add(:date_of_death, :before_birth)
  end
end
