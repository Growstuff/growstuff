# frozen_string_literal: true

# CropBot has read a member's seed packets and has facts to suggest. Many packets are read at once, so this is
# about them all: the record is the member, and one unread notification stands for every seed. In the bell only.
class SeedSuggestionsNotifier < ApplicationNotifier
  self.delivery_methods = delivery_methods.except(:email)

  def self.unread_by?(member)
    member.notifications.unread.joins(:event).exists?(noticed_events: { type: name })
  end

  def acting_member
    Member.cropbot
  end
end
