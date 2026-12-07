# frozen_string_literal: true

# What someone did in a day, as one thing to comment on. A row is made when the first comment is.
class CreateDayUpdates < ActiveRecord::Migration[8.1]
  def change
    create_table :day_updates do |t|
      t.references :owner, null: false, foreign_key: { to_table: :members }, index: false
      t.date :day, null: false
      t.integer :comments_count, default: 0
      t.timestamps
    end
    add_index :day_updates, %i(owner_id day), unique: true
  end
end
