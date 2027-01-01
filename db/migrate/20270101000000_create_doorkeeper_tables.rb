# frozen_string_literal: true

# Tables for Doorkeeper, which lets members connect apps with OAuth. See config/initializers/doorkeeper.rb.
class CreateDoorkeeperTables < ActiveRecord::Migration[8.1]
  def change
    create_table :oauth_applications do |t|
      t.string :name, null: false
      t.string :uid, null: false, index: { unique: true }
      # Apps known from their metadata document have no secret.
      t.string :secret
      t.text :redirect_uri, null: false
      t.string :scopes, null: false, default: ''
      t.boolean :confidential, null: false, default: true
      # When the app was first added from its metadata document.
      t.datetime :client_id_metadata_materialized_at
      t.timestamps
    end

    create_table :oauth_access_grants do |t|
      t.references :resource_owner, null: false, foreign_key: { to_table: :members }
      t.references :application, null: false, foreign_key: { to_table: :oauth_applications }
      t.string :token, null: false, index: { unique: true }
      t.integer :expires_in, null: false
      t.text :redirect_uri, null: false
      t.string :scopes, null: false, default: ''
      t.text :resource
      # The PKCE challenge. Doorkeeper refuses every sign-in without these two.
      t.string :code_challenge
      t.string :code_challenge_method
      # The token the code was exchanged for, so that using a code twice ends it.
      t.references :access_token
      t.datetime :created_at, null: false
      t.datetime :revoked_at
    end

    create_table :oauth_access_tokens do |t|
      t.references :resource_owner, foreign_key: { to_table: :members }
      t.references :application, null: false, foreign_key: { to_table: :oauth_applications }
      t.string :token, null: false, index: { unique: true }
      t.string :refresh_token, index: { unique: true }
      t.string :previous_refresh_token, null: false, default: ''
      t.integer :expires_in
      t.string :scopes
      t.text :resource
      t.datetime :created_at, null: false
      t.datetime :revoked_at
      t.index %i(previous_refresh_token created_at), name: 'index_oauth_access_tokens_on_previous_refresh_token'
    end
  end
end
