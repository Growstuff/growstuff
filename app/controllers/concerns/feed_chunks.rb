# frozen_string_literal: true

# A small chunk of a feed of days, as JSON, for "Show earlier days": its HTML, and where to ask for the one after.
module FeedChunks
  extend ActiveSupport::Concern

  private

  def render_feed_chunk(neighbours)
    after = params[:after].presence
    chunk = Rails.cache.fetch(neighbours.cache_key('chunk', neighbours.offset, after), expires_in: Neighbours::FEED_CACHE_FOR) do
      feed_chunk(neighbours, after)
    end
    render json: chunk
  end

  def feed_chunk(neighbours, after)
    html = render_to_string(partial: 'neighbours/days', formats: [:html], locals: { neighbours:, after: after && Date.iso8601(after) })
    { html:, next: (helpers.next_feed_path(neighbours) if neighbours.more_feed?) }
  end
end
