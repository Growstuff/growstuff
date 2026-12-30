# frozen_string_literal: true

# Be sure to restart your server when you modify this file.

# See https://developer.mozilla.org/en-US/docs/Web/HTTP/Headers/Content-Security-Policy
Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self, :https
    policy.base_uri :self
    policy.object_src :none
    policy.frame_ancestors :self
    # Some photos are kept with an http address.
    policy.img_src :self, :https, :http, :data, :blob
    policy.font_src :self, :https, :data
    policy.style_src :self, :https, :unsafe_inline
    policy.worker_src :self, :blob
    # Only scripts with the page's nonce run, and what those load, such as reCAPTCHA and the analytics. Browsers that
    # know strict-dynamic ignore the other two, which are for those that don't.
    policy.script_src :strict_dynamic, :self, :https
  end

  config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w(script-src)
  # javascript_include_tag and javascript_tag add the nonce themselves.
  config.content_security_policy_nonce_auto = true

  # Query Diet and the error page's console put scripts of their own in the page.
  config.content_security_policy_report_only = Rails.env.development?
end
