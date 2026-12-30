# frozen_string_literal: true

require Rails.root.join('lib/ignore_forwarded_host')

# A Codespace is reached through a proxy that says which host it is in this header.
Rails.application.config.middleware.insert_before 0, IgnoreForwardedHost unless Rails.env.development?
