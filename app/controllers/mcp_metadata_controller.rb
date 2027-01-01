# frozen_string_literal: true

# The document that tells an assistant where to sign in to use the MCP endpoint. Its address is in the endpoint's answer
# to a request without a token.
class McpMetadataController < ActionController::API
  def show
    expires_in 1.hour, public: true
    render json: GrowstuffMcp.metadata(request.host).to_h
  end
end
