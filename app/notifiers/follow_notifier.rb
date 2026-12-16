# frozen_string_literal: true

# Someone followed the member. The record is the member followed, so that all their new followers are about the
# same thing.
class FollowNotifier < ApplicationNotifier
  required_param :follow

  def acting_member
    params[:follow]&.follower
  end
end
