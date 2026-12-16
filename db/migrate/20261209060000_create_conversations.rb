# frozen_string_literal: true

# Private messages between members, replacing Mailboxer's. A conversation has the members in it, each with when they
# last read it and whether they have put it in the trash, and the messages in it.
class CreateConversations < ActiveRecord::Migration[8.1]
  def change
    create_table :conversations do |t|
      t.string :subject, null: false, default: ''
      # What it is about, such as the seeds someone asked about.
      t.references :topic, polymorphic: true, index: true
      t.datetime :last_message_at, null: false
      # Where it came from, so that moving the old ones can be stopped and carried on.
      t.integer :mailboxer_conversation_id, index: { unique: true }
      t.timestamps
    end

    create_table :conversation_participants do |t|
      t.references :conversation, null: false, foreign_key: { on_delete: :cascade }
      t.references :member, null: false, foreign_key: { on_delete: :cascade }
      t.datetime :last_read_at
      t.datetime :trashed_at
      t.timestamps
    end
    add_index :conversation_participants, %i(conversation_id member_id), unique: true, name: 'index_participants_on_conversation_and_member'
    add_index :conversation_participants, %i(member_id trashed_at)

    create_table :messages do |t|
      t.references :conversation, null: false, foreign_key: { on_delete: :cascade }
      t.references :sender, null: false, foreign_key: { to_table: :members, on_delete: :cascade }
      t.text :body, null: false
      t.timestamps
    end
    add_index :messages, %i(conversation_id created_at)
  end
end
