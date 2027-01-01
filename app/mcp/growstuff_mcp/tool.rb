# frozen_string_literal: true

module GrowstuffMcp
  # The base of Growstuff's MCP tools. A tool says what it does and what arguments it takes (a JSON schema the
  # assistant reads), and implements `run(member, **arguments)`, which returns a Hash, an Array or a Listing to send back
  # as JSON.
  #
  # Records are read and written through the v1 API's resources, in `with_resource`, so the API's checks apply.
  class Tool < MCP::Tool
    NOT_ALLOWED = 'The member has not allowed this. They can connect the assistant to Growstuff again and allow it.'

    PAGE_SIZE = 100
    # For the input schema of a tool that answers with a Listing.
    PAGE_PROPERTY = { type: 'integer', minimum: 1, description: "Which page, of #{PAGE_SIZE} each. Defaults to 1." }.freeze

    # One page of a longer list, and a note for the assistant when there is more to ask for.
    Listing = Data.define(:items, :page, :pages) do
      def note
        "This is page #{page} of #{pages}. Ask for page #{page + 1} to see more." if page < pages
      end
    end

    class << self
      # Arguments a tool doesn't list are refused, and the assistant told which, rather than passed on.
      def input_schema(*schema)
        schema.empty? ? super : super({ additionalProperties: false, **schema.first })
      end

      def call(server_context:, **arguments)
        member = Member.find_by(id: server_context.auth_info&.subject)
        return error('Sign in to Growstuff first.') unless member
        return error(NOT_ALLOWED) unless server_context.auth_info.scope?(scope)

        respond(run(member, **arguments))
      # Each of these is the assistant's to fix, so it is told why, as a tool error, as the API would answer 4xx.
      rescue CanCan::AccessDenied
        error("You can't change that.")
      rescue InvalidRecord, ActiveRecord::RecordNotFound, Graphiti::Errors::RecordNotFound,
             *Api::V1::BaseController::BAD_REQUEST_ERRORS => e
        error(e.message)
      end

      private

      # What the member has to have allowed for this tool: changing things, unless it only reads.
      def scope
        annotations_value.read_only_hint ? READ_SCOPE : WRITE_SCOPE
      end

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

      # One page of `scope`, each record as the block describes it.
      def list_page(member, resource_class, scope, page:, **params, &)
        records = list(member, resource_class, scope, **params, page: { size: PAGE_SIZE, number: page })
        Listing.new(items: records.map(&), page: page, pages: scope.count.fdiv(PAGE_SIZE).ceil)
      end

      def invalid!(record)
        refuse!(record.errors.full_messages.to_sentence)
      end

      # Ends the call, with what the assistant should do differently.
      def refuse!(message)
        raise InvalidRecord, message
      end

      def respond(data)
        items, note = data.is_a?(Listing) ? [data.items, data.note] : [data, nil]
        MCP::Tool::Response.new([JSON.pretty_generate(items), note].compact.map { |text| { type: 'text', text: text } })
      end

      def error(message)
        MCP::Tool::Response.new([{ type: 'text', text: message }], error: true)
      end
    end

    # A record that didn't save, with the reasons a member would see on the website.
    class InvalidRecord < StandardError; end
  end
end
