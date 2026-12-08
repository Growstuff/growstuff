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
end
