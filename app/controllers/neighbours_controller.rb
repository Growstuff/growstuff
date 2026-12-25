# frozen_string_literal: true

# What the gardeners a member follows, and the ones near them, are up to.
class NeighboursController < ApplicationController
  include FeedChunks

  skip_authorize_resource
  before_action :authenticate_member!

  def show
    current_member.feature_seen!(:neighbours)
    @neighbours = Neighbours.new(current_member, scope: params[:scope], limit: Neighbours::FIRST_FEED_EVENTS)
  end

  # The next small chunk of the feed, for "Show earlier days".
  def feed
    render_feed_chunk(Neighbours.new(current_member, scope: params[:scope], offset: params[:offset]))
  end
end
