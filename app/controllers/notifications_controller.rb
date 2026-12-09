# frozen_string_literal: true

# What has happened that a member is told about, in groups. Private messages are in the inbox, not here.
class NotificationsController < ApplicationController
  before_action :authenticate_member!

  def index
    @groups = NotificationGroup.page_for(current_member, page: params[:page])
  end

  # The latest few, for the menu under the bell to show when it is told there is another.
  def menu
    render partial: 'notifications/menu'
  end

  # Opening a group marks it read and goes on to what it was about.
  def show
    group = NotificationGroup.containing(current_member.notifications.find(params[:id]))
    return redirect_to(notifications_path) unless group

    group.mark_as_read
    NotificationsChannel.update(current_member)
    redirect_to notification_target(group)
  end

  def read_all
    current_member.notifications.unread.mark_as_read
    NotificationsChannel.update(current_member)
    redirect_back_or_to notifications_path
  end

  private

  # A new follower is their profile, or the list of followers if there are several. A comment is the comment,
  # and the rest are the thing they were about.
  def notification_target(group)
    if group.kind == 'follow'
      only = group.actors.first if group.actor_count == 1
      only ? member_path(only) : member_followers_path(current_member)
    elsif group.topic.nil?
      notifications_path
    else
      polymorphic_path(group.topic, anchor: (helpers.comment_anchor(group.comment) if group.kind == 'comment'))
    end
  end
end
