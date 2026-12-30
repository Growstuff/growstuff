# frozen_string_literal: true

# Tells a member's open pages when their notifications change, so the number on the bell is right without a reload.
# Each member has their own stream, and only they can listen to it.
class NotificationsChannel < ApplicationCable::Channel
  def subscribed
    stream_for current_member
  end

  # What a page is told: how many lines are unread, and how to say so to someone who cannot see the number.
  def self.payload_for(member)
    unread = NotificationGroup.unread_count(member)
    { unread:, label: (if unread.positive?
                         I18n.with_locale(member.locale || I18n.default_locale) do
                           I18n.t('notifications.bell.unread', count: unread)
                         end
                       end) }
  end

  # Tell the member's open pages how many are unread now.
  def self.update(member)
    broadcast_to(member, payload_for(member))
  end
end
