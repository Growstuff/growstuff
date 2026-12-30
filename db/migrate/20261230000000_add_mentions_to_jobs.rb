# frozen_string_literal: true

class AddMentionsToJobs < ActiveRecord::Migration[8.1]
  def change
    add_column :jobs, :mentions, :jsonb
  end
end
