# frozen_string_literal: true

class DomesticatedAnimal < ApplicationRecord
  include PhotoCapable
  include Jobbable

  belongs_to :owner, class_name: 'Member', inverse_of: :domesticated_animals
  has_many :animal_tags, dependent: :delete_all
  has_many :weights, class_name: 'AnimalWeight', dependent: :delete_all, inverse_of: :domesticated_animal
  has_many :eggs, class_name: 'AnimalEgg', dependent: :delete_all, inverse_of: :domesticated_animal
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
  normalizes :kept_for, with: ->(value) { value.strip.presence }
  # The kinds of animal that are milked.
  DAIRY_CATEGORIES = %w(goat cattle sheep).freeze
  # The kinds of animal that are kept for wool, fleece, mohair or angora.
  FIBRE_CATEGORIES = %w(sheep alpaca llama goat rabbit).freeze
  # The headings a member's animals are listed under, each with its kinds of animal in the order to list them. Every
  # category is in one group, though a meat animal is never listed under companion animals: see #group.
  GROUPS = {
    'birds'                         => %w(chicken duck goose turkey quail guinea_fowl pigeon),
    'farm_animals'                  => %w(cattle sheep goat pig alpaca llama),
    'companion_and_working_animals' => %w(dog cat horse donkey rabbit guinea_pig ferret),
    'other'                         => %w(other)
  }.freeze
  # The kinds of animal that lay eggs to be kept for: the birds.
  EGG_CATEGORIES = GROUPS['birds']
  # Kept as company, not for meat.
  COMPANION_CATEGORIES = %w(dog cat).freeze

  before_validation :clear_uses_that_do_not_apply

  validates :name, :species, presence: true
  validates :name, :species, :breed, :kept_for, :description, length: { maximum: 255 }
  validate :death_not_before_birth

  def to_s
    name
  end

  # The heading to list it under. An animal kept for meat is livestock, whatever kind it is.
  def group
    default = GROUPS.find { |_group, categories| categories.include?(category) }.first
    default == 'companion_and_working_animals' && meat_animal? ? 'farm_animals' : default
  end

  def dairy_category?
    DAIRY_CATEGORIES.include?(category)
  end

  def meat_category?
    COMPANION_CATEGORIES.exclude?(category)
  end

  def egg_category?
    EGG_CATEGORIES.include?(category)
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
    self.lays_eggs = false unless egg_category?
    self.meat_animal = false unless meat_category?
  end

  def death_not_before_birth
    return unless date_of_birth && date_of_death && date_of_death < date_of_birth

    errors.add(:date_of_death, :before_birth)
  end
end
