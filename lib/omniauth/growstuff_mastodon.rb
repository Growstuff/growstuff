# frozen_string_literal: true

require 'omniauth-mastodon'

module OmniAuth
  module Strategies
    #
    # omniauth-mastodon, but a mistyped or unusable server is a failed login, not a 500.
    #
    # The gem asks for credentials (our MastodonClientService) before OmniAuth's own
    # error handling starts, so anything it raises would otherwise escape as an exception.
    # `fail!` sends it to OmniauthCallbacksController#failure instead.
    #
    class GrowstuffMastodon < Mastodon
      # Only identity is needed: who is this account? That is verify_credentials.
      # Defined here, not in MastodonClientService, because the Devise initializer
      # needs it at boot and app/ classes can't be autoloaded that early.
      SCOPE = 'read:accounts'

      # A server described an account that lives on some other server.
      class WrongServer < StandardError; end

      def request_phase
        super
      rescue ::MastodonClientService::Error => e
        fail!(:invalid_instance, e)
      end

      def callback_phase
        super
      rescue ::MastodonClientService::Error => e
        fail!(:invalid_instance, e)
      rescue WrongServer => e
        fail!(:wrong_server, e)
      end

      # Anyone can run a server, and it can say anything about an account. We identify a
      # member by their account number and the server in their profile address, so a server
      # may only speak for its own accounts. Checked on every call, not only the first.
      def raw_info
        super.tap { |account| ensure_from_this_server!(account) }
      end

      private

      # The server is the one that gave us the access token, not what was typed in.
      def ensure_from_this_server!(account)
        server = host_of(access_token.client.site)
        profile = host_of(account['url']) if account.is_a?(Hash)
        return if server.present? && profile == server

        raise WrongServer, "#{server} described an account on #{profile.inspect}"
      end

      def host_of(address)
        URI.parse(address.to_s).host&.downcase
      rescue URI::InvalidURIError
        nil
      end

      # Only the server matters: Mastodon asks whoever is logged in there to approve, so a
      # username typed here would be ignored. Take a bare server (mastodon.social), a pasted
      # address (https://mastodon.social/@alice), or the old you@mastodon.social, and hand the
      # upstream strategy "@server". It splits on @ and uses what follows the last one.
      def identifier
        server = super.to_s.sub(%r{\Ahttps?://}, '').split('/').first.to_s.split('@').last
        "@#{server}" if server.present?
      end
    end
  end
end
