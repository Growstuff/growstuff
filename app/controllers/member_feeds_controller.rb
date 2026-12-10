# frozen_string_literal: true

# The next days of what a member has been doing, on their profile.
class MemberFeedsController < ApplicationController
  include FeedChunks

  skip_authorize_resource

  def show
    member = Member.confirmed.kept.find_by!(slug: params[:member_slug])
    render_feed_chunk(Neighbours.profile(member, viewer: current_member, offset: params[:offset]))
  end
end
