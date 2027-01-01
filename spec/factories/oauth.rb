# frozen_string_literal: true

FactoryBot.define do
  # An app known from the document at its uid, as an AI assistant is.
  factory :oauth_application, class: 'Doorkeeper::Application' do
    sequence(:uid) { |n| "https://assistant.example/#{n}" }
    name { 'assistant.example: Helper' }
    redirect_uri { 'https://assistant.example/callback' }
    confidential { false }
    scopes { 'mcp:read mcp:write' }
    client_id_metadata_materialized_at { Time.current }
  end

  factory :oauth_access_token, class: 'Doorkeeper::AccessToken' do
    application factory: :oauth_application
    resource_owner_id { create(:member).id }
    scopes { 'mcp:read mcp:write' }
    expires_in { 1.hour.to_i }
  end
end
