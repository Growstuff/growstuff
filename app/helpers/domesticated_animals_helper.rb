# frozen_string_literal: true

module DomesticatedAnimalsHelper
  # Whether the signed in member can add animals to this member's list, which is only their own.
  def can_add_animal?(member)
    current_member == member && can?(:create, DomesticatedAnimal)
  end

  # Whether to offer the add-animals prompt in place of an empty list.
  def show_animals_prompt?(member, animals)
    can_add_animal?(member) && animals.empty? && !member.animals_prompt_dismissed?
  end

  # The animal's best photo, or a drawing of its kind of animal to stand in for one.
  def animal_photo_url(animal)
    animal.default_photo&.thumbnail_url || image_path("animals/#{animal.category}.svg")
  end

  # What an animal is kept for, in words: "Meat and dairy".
  def animal_uses(animal)
    uses = { meat: animal.meat_animal?, dairy: animal.dairy_animal?, fibre: animal.fibre_animal? }.select { |_use, kept| kept }.keys
    uses.map { |use| t("domesticated_animals.uses.#{use}") }.to_sentence.upcase_first
  end

  # What to chart for an animal's weight: the unit it was last weighed in, and each day's weight in that unit.
  def weight_series(animal)
    weights = animal.weights.chronological.to_a
    return [nil, {}] if weights.empty?

    unit = weights.last.weight_unit
    [unit, weights.to_h { |weight| [weight.weighed_on.iso8601, weight.weight_in(unit)] }]
  end

  # The unit offered first when recording a weight: the one used last, as people keep to one unit.
  def default_weight_unit(animal)
    animal.weights.chronological.last&.weight_unit || 'kg'
  end

  # What the record-a-weight dialog needs: where to post, its wording and the units, the last one used first.
  def weight_dialog_props(animal)
    labels = %i(when quantity unit cancel save future).index_with { |key| t("domesticated_animals.weight.#{key}") }
    { url: domesticated_animal_weights_path(animal), label: t('domesticated_animals.weight.record'),
      title: t('domesticated_animals.weight.modal_title', animal: animal.name), labels:,
      units: AnimalWeight::UNITS, default_unit: default_weight_unit(animal) }
  end

  # Animals under their group, then their kind: [[group, [[category, animals]]]], leaving out what the member has none of.
  # The kinds in a group are in the order the groups list them, and the animals of a kind in the order given.
  def grouped_animals(animals)
    by_group = animals.group_by(&:group)
    order = DomesticatedAnimal::GROUPS.values.flatten
    DomesticatedAnimal::GROUPS.keys.filter_map do |group|
      next unless by_group[group]

      [group, by_group[group].group_by(&:category).sort_by { |category, _animals| order.index(category) }]
    end
  end
end
