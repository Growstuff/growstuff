# frozen_string_literal: true

class CreateAccountDeletionConfirmations < ActiveRecord::Migration[8.1]
  def change
    create_table :account_deletion_confirmations do |t| # rubocop:disable Rails/CreateTableWithTimestamps -- only expiry matters
      t.references :member, null: false, foreign_key: true, type: :integer
      t.string :token_digest, null: false
      t.datetime :expires_at, null: false
      t.index :token_digest, unique: true
      t.index :expires_at
    end
  end
end
