# frozen_string_literal: true

# Seeds, observations and jobs can be commented on, as plantings and harvests already can.
class AddCommentsCountToSeedsObservationsAndJobs < ActiveRecord::Migration[8.1]
  def change
    add_column :seeds, :comments_count, :integer, default: 0
    add_column :observations, :comments_count, :integer, default: 0
    add_column :jobs, :comments_count, :integer, default: 0
  end
end
