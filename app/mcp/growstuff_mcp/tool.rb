# frozen_string_literal: true

module GrowstuffMcp
  # The base of Growstuff's MCP tools. A tool says what it does and what arguments it takes (a JSON schema the
  # assistant reads), and implements `run(member, **arguments)`, which returns a Hash or Array to send back as JSON.
  #
  # Records are read and written through the v1 API's resources, in `with_resource`, so the API's checks apply.
  class Tool < MCP::Tool
    class << self
      def call(server_context:, **arguments)
        member = Member.find_by(id: server_context.auth_info&.subject)
        return error('Sign in with your Growstuff API token.') unless member

        respond(run(member, **arguments))
      # Each of these is the assistant's to fix, so it is told why, as a tool error, as the API would answer 4xx.
      rescue CanCan::AccessDenied
        error("You can't change that.")
      rescue InvalidRecord, ActiveRecord::RecordNotFound, Graphiti::Errors::RecordNotFound,
             *Api::V1::BaseController::BAD_REQUEST_ERRORS => e
        error(e.message)
      end

      private

      def run(_member, **)
        raise NotImplementedError
      end

      # Runs the block as the API would run a request for `resource_class`'s `action` by `member`.
      def with_resource(member, resource_class, action, &)
        Graphiti.with_context(ResourceContext.new(member, resource_class), action, &)
      end

      # Builds and saves a new record through the resource, as POST /api/v1/<type> does.
      def create(member, resource_class, attributes)
        with_resource(member, resource_class, :create) do
          resource = resource_class.build(data: { type: resource_class.type.to_s, attributes: attributes.compact })
          resource.save ? resource.data : invalid!(resource.data)
        end
      end

      # Changes a record through the resource, as PATCH /api/v1/<type>/<id> does.
      def update(member, resource_class, id, attributes)
        with_resource(member, resource_class, :update) do
          resource = resource_class.find(id: id, data: { type: resource_class.type.to_s, id: id.to_s, attributes: attributes })
          Graphiti.context[:object].authorize!(:update, resource.data)
          resource.update_attributes ? resource.data : invalid!(resource.data)
        end
      end

      # The records `scope` holds that the resource would list, as GET /api/v1/<type> does.
      def list(member, resource_class, scope, params = {})
        with_resource(member, resource_class, :index) { resource_class.all(params, scope).data }
      end

      def invalid!(record)
        raise InvalidRecord, record.errors.full_messages.to_sentence
      end

      def respond(data)
        MCP::Tool::Response.new([{ type: 'text', text: JSON.pretty_generate(data) }])
      end

      def error(message)
        MCP::Tool::Response.new([{ type: 'text', text: message }], error: true)
      end
    end

    # A record that didn't save, with the reasons a member would see on the website.
    class InvalidRecord < StandardError; end
  end
end
