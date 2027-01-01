# frozen_string_literal: true

module OauthHelper
  LOOPBACK_HOSTS = %w(localhost 127.0.0.1 [::1]).freeze

  # The site an app's description came from, which is the only part of who it says it is that has been checked.
  def app_site(client)
    URI(client.uid).host
  end

  # What an app calls itself. Doorkeeper stores it after the site, as "assistant.example: Helper".
  def app_name(client)
    client.name.delete_prefix("#{app_site(client)}: ")
  end

  def scope_icon(scope)
    scope.to_s == GrowstuffMcp::WRITE_SCOPE ? 'pen' : 'eye'
  end

  # Whether an app asks to be sent back to the member's own computer, where anything could be listening.
  def loopback_redirect?(redirect_uri)
    LOOPBACK_HOSTS.include?(URI(redirect_uri).host)
  end

  # What Doorkeeper needs back with the member's answer.
  def authorization_fields(pre_auth)
    fields = { client_id: pre_auth.client.uid, redirect_uri: pre_auth.redirect_uri, state: pre_auth.state,
               response_type: pre_auth.response_type, response_mode: pre_auth.response_mode, scope: pre_auth.scope,
               code_challenge: pre_auth.code_challenge, code_challenge_method: pre_auth.code_challenge_method }
    resources = Array(pre_auth.resource_indicators).map { |resource| hidden_field_tag('resource[]', resource, id: nil) }
    safe_join(fields.map { |name, value| hidden_field_tag(name, value, id: nil) } + resources)
  end
end
