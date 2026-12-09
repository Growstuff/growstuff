# frozen_string_literal: true

# Who did the thing a notification is about, so that "kate, sam and 3 others" can be worked out in the database.
class AddActorToNoticedEvents < ActiveRecord::Migration[8.1]
  def change
    add_reference :noticed_events, :actor, index: true, foreign_key: false
  end
end
