# frozen_string_literal: true

module GrowstuffMcp
  # Turns the bearer token on an MCP request into the member it belongs to. For now that is the member's v1 API
  # token. The MCP library asks only for something that answers `verify(token)`, so OAuth tokens (#591) can take
  # its place later without changing the tools.
  class ApiTokenVerifier < MCP::Server::OAuth::TokenVerifier
    def verify(token)
      member = Member.for_api_token(token)
      raise MCP::Server::OAuth::InvalidTokenError, 'Unknown or revoked API token' unless member
      # An admin can change much more than their own records, which is too much to hand to an assistant.
      raise MCP::Server::OAuth::InvalidTokenError, 'Admins cannot use the MCP endpoint' if member.role?(:admin)

      # An API token can do anything the API allows, so it has no narrower scopes to give.
      MCP::Server::OAuth::AccessToken.new(token: token, subject: member.id.to_s)
    end
  end
end
