# frozen_string_literal: true

module GrowstuffMcp
  # Turns the bearer token on an MCP request into the member it belongs to, and what it allows. It is either one an
  # assistant got when the member connected it with OAuth, or the member's own v1 API token.
  class TokenVerifier < MCP::Server::OAuth::TokenVerifier
    def verify(token)
      member, scopes = from_oauth(token) || from_api_token(token)
      raise MCP::Server::OAuth::InvalidTokenError, 'Unknown, expired or revoked token' unless member
      # An admin can change much more than their own records, which is too much to hand to an assistant.
      raise MCP::Server::OAuth::InvalidTokenError, 'Admins cannot use the MCP endpoint' if member.role?(:admin)

      MCP::Server::OAuth::AccessToken.new(token: token, subject: member.id.to_s, scopes: scopes)
    end

    private

    # These tokens are only ever for this endpoint: their scopes are its own, and Doorkeeper refuses to make one for
    # anything else (see resource_indicator_validator in its initializer).
    def from_oauth(token)
      access_token = Doorkeeper::AccessToken.by_token(token)
      return unless access_token&.accessible?

      # Now that the assistant has the new token, the refresh token it came from is finished with.
      access_token.revoke_previous_refresh_token!
      member = Member.find_by(id: access_token.resource_owner_id)
      [member, access_token.scopes.to_a] if member
    end

    # An API token can do anything the API allows.
    def from_api_token(token)
      member = Member.for_api_token(token)
      [member, [READ_SCOPE, WRITE_SCOPE]] if member
    end
  end
end
