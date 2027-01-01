# frozen_string_literal: true

# Lets a member connect an app to their account with OAuth, without giving it their password or API token. For now the
# only thing a connected app can use is the MCP endpoint (see app/mcp/growstuff_mcp.rb): the v1 API doesn't take these
# tokens.
Doorkeeper.configure do
  orm :active_record
  base_controller 'ApplicationController'

  # Someone not signed in is sent to do that first, then brought back to finish connecting the app.
  resource_owner_authenticator { current_member || warden.authenticate!(scope: :member) }

  # Where apps are told this server is. They check it against the address they started from.
  issuer Rails.configuration.x.api_base_url

  grant_flows %w(authorization_code)
  # An app has to prove that it is the one that asked for the code.
  force_pkce
  pkce_code_challenge_methods %w(S256)

  default_scopes :'mcp:read'
  optional_scopes :'mcp:write'
  enforce_configured_scopes

  # An app is known by the https address of a document that describes it, which Doorkeeper fetches when a member connects
  # it. So any app can be connected, and nobody has to register it here first. The member is shown the address.
  use_client_id_metadata_documents scopes: %w(mcp:read mcp:write)
  # Assistants that run on the member's own computer are sent back to an address on it.
  allow_http_loopback_redirect_uris true

  # A token can name what it is for, which can only be the MCP endpoint.
  resource_indicator_validator ->(resources, _client) { resources.all? { |resource| GrowstuffMcp.resources.include?(resource) } }

  # A connection lasts until the member ends it, with a refresh token that is replaced each time it is used. The one
  # before still works for a minute, in case the answer with the new one was lost.
  access_token_expires_in 1.hour
  use_refresh_token
  refresh_token_transition_period 1.minute

  # Kept as digests, so a copy of the database can't be used to sign in.
  hash_token_secrets

  access_token_methods :from_bearer_authorization
  allow_token_introspection false
end
