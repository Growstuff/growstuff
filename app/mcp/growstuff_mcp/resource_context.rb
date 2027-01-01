# frozen_string_literal: true

module GrowstuffMcp
  # What the v1 API's Graphiti resources expect of the controller they run in: who is writing, which resource the
  # request is for, and CanCan's checks. With this a tool builds and saves records exactly as the API does, with the
  # same ownership and permission checks (see ApplicationResource).
  class ResourceContext
    attr_reader :current_user, :resource_class

    delegate :authorize!, :can?, to: :current_ability

    def initialize(current_user, resource_class)
      @current_user = current_user
      @resource_class = resource_class
    end

    def current_ability
      @current_ability ||= Ability.new(current_user)
    end
  end
end
