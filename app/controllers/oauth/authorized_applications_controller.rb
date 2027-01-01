# frozen_string_literal: true

module Oauth
  # Disconnects an app. The connected apps are listed on the Apps tab of the settings page.
  class AuthorizedApplicationsController < Doorkeeper::AuthorizedApplicationsController
    include BackToSettings

    def index
      redirect_to apps_tab_path
    end

    def destroy
      Doorkeeper::Application.revoke_tokens_and_grants_for(params[:id], current_member)
      redirect_to apps_tab_path, notice: t('oauth.authorized_applications.disconnected')
    end
  end
end
