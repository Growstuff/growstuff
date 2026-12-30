# frozen_string_literal: true

# Heroku passes on whatever X-Forwarded-Host or Forwarded header a request came with, and Rails and OmniAuth would
# believe it when making links back to the site. The Host header is the one Heroku itself uses to find the site.
class IgnoreForwardedHost
  HEADERS = %w(HTTP_X_FORWARDED_HOST HTTP_FORWARDED).freeze

  def initialize(app)
    @app = app
  end

  def call(env)
    HEADERS.each { |header| env.delete(header) }
    @app.call(env)
  end
end
