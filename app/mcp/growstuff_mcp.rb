# frozen_string_literal: true

# The MCP endpoint, at /mcp. MCP (Model Context Protocol) is the standard way for an AI assistant to use an app: the
# assistant asks which tools there are, then calls them with JSON arguments. It is JSON-RPC over HTTP POST, so it
# runs inside this app like the v1 API and needs no other service.
#
# A member connects an assistant with OAuth (see config/initializers/doorkeeper.rb), or gives it their API token, as for
# the v1 API. Every write goes through the v1 API's resources, so the same ownership and permission checks apply. See
# docs/plans/mcp-server.md.
module GrowstuffMcp
  TOOLS = [
    Tools::FindCrops,
    Tools::ListGardens,
    Tools::ListPlantings,
    Tools::AddHarvest,
    Tools::AddObservation,
    Tools::FinishPlanting,
    Tools::ListJobs,
    Tools::AddJob,
    Tools::UpdateJob,
    Tools::ListSeeds,
    Tools::AddSeed
  ].freeze

  # What a member can allow an assistant they connect to do.
  READ_SCOPE = 'mcp:read'
  WRITE_SCOPE = 'mcp:write'

  INSTRUCTIONS = <<~TEXT
    Growstuff is an open-source food gardening site. These tools work on the signed-in member's own records.
    Jobs, seeds, harvests and notes are public on Growstuff, so don't put private information in them.
    To record a seed or link a job to a crop, find the crop's id with find_crops first. For a harvest from a planting, a
    note or job about one, or to finish one, find the planting's id with list_plantings.
  TEXT

  def self.server
    MCP::Server.new(
      name:         'growstuff',
      title:        'Growstuff',
      version:      '1.0.0',
      website_url:  Rails.configuration.x.api_base_url,
      instructions: INSTRUCTIONS,
      tools:        TOOLS
    )
  end

  # Stateless, with JSON responses: each POST stands alone, so any web process can answer it and nothing is kept
  # between requests. `host` is the one it is called on, as an assistant checks that what it is told the endpoint's
  # address is matches the one it was given.
  def self.transport(host)
    MCP::Server::Transports::StreamableHTTPTransport.new(
      server,
      stateless:            true,
      enable_json_response: true,
      allowed_hosts:        allowed_hosts,
      token_verifier:       TokenVerifier.new,
      resource_metadata:    metadata(host)
    )
  end

  # Tells an assistant that isn't signed in where to do that (RFC 9728).
  def self.metadata(host)
    MCP::Server::OAuth::ProtectedResourceMetadata.new(
      resource:              resource(host),
      authorization_servers: [Rails.configuration.x.api_base_url],
      scopes_supported:      [READ_SCOPE, WRITE_SCOPE],
      resource_name:         'Growstuff'
    )
  end

  # The endpoint's address on one of the hosts, or on the main one if it isn't one of them.
  def self.resource(host = nil)
    uri = URI(Rails.configuration.x.api_base_url)
    uri.host = host if allowed_hosts.include?(host)
    uri.path = '/mcp'
    uri.to_s
  end

  # Every address the endpoint has.
  def self.resources
    allowed_hosts.map { |host| resource(host) }
  end

  # The site answers both with and without www, so the endpoint does too. The library refuses any other host.
  def self.allowed_hosts
    host = URI(Rails.configuration.x.api_base_url).host.delete_prefix('www.')
    [host, "www.#{host}"]
  end

  # What the routes mount. The transports are built on the first request, so that in development they are built again
  # after code is reloaded.
  class Endpoint
    def self.call(env)
      transport(Rack::Request.new(env).host).call(env)
    end

    # One for each host. The first refuses any other host itself.
    def self.transport(host)
      @transports ||= GrowstuffMcp.allowed_hosts.index_with { |allowed| GrowstuffMcp.transport(allowed) }
      @transports[host] || @transports.values.first
    end
  end
end
