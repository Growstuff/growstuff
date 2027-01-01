# frozen_string_literal: true

# The MCP endpoint, at /mcp. MCP (Model Context Protocol) is the standard way for an AI assistant to use an app: the
# assistant asks which tools there are, then calls them with JSON arguments. It is JSON-RPC over HTTP POST, so it
# runs inside this app like the v1 API and needs no other service.
#
# A member signs in with their API token, as for the v1 API, and every write goes through the v1 API's resources,
# so the assistant can do no more than the member could do with that token. See docs/plans/mcp-server.md.
module GrowstuffMcp
  TOOLS = [
    Tools::FindCrops,
    Tools::ListGardens,
    Tools::ListPlantings,
    Tools::AddHarvest,
    Tools::ListJobs,
    Tools::AddJob,
    Tools::UpdateJob,
    Tools::ListSeeds,
    Tools::AddSeed
  ].freeze

  INSTRUCTIONS = <<~TEXT
    Growstuff is an open-source food gardening site. These tools work on the signed-in member's own records.
    Jobs, seeds and harvests are public on Growstuff, so don't put private information in them.
    To record a seed or link a job to a crop, find the crop's id with find_crops first. For a harvest from a planting, or
    a job about one, find the planting's id with list_plantings.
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
  # between requests.
  def self.transport
    MCP::Server::Transports::StreamableHTTPTransport.new(
      server,
      stateless:            true,
      enable_json_response: true,
      allowed_hosts:        allowed_hosts,
      token_verifier:       ApiTokenVerifier.new
    )
  end

  # The site answers both with and without www, so the endpoint does too. The library refuses any other host.
  def self.allowed_hosts
    host = URI(Rails.configuration.x.api_base_url).host.delete_prefix('www.')
    [host, "www.#{host}"]
  end

  # What the routes mount. The transport is built on the first request, so that in development it is built again
  # after code is reloaded.
  class Endpoint
    def self.call(env)
      transport.call(env)
    end

    def self.transport
      @transport ||= GrowstuffMcp.transport
    end
  end
end
