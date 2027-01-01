# frozen_string_literal: true

module Oauth
  # Asks a member whether to connect an app.
  class AuthorizationsController < Doorkeeper::AuthorizationsController
    layout 'application'

    # Signing in brings them back here by itself. Kept, it would also bring them back the next time.
    skip_after_action :store_location
    before_action :refuse_admins

    private

    # Everything a connected app can use refuses admins (see GrowstuffMcp::TokenVerifier), so say so before they connect.
    def refuse_admins
      redirect_to edit_member_registration_path(anchor: 'apps'), alert: t('oauth.authorizations.no_admins') if current_member.role?(:admin)
    end
  end
end
