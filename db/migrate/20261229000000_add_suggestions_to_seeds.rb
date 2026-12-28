# frozen_string_literal: true

class AddSuggestionsToSeeds < ActiveRecord::Migration[8.1]
  def change
    add_column :seeds, :suggestions, :jsonb,
               comment: 'What a program read on the packet, for the owner to accept or not. Null until it has been looked at.'
  end
end
