# frozen_string_literal: true

# A member in a conversation: when they last read it, so that what is after is unread, and whether they have put it in
# their trash. Each member has their own, so deleting one is not deleting it for the others.
class ConversationParticipant < ApplicationRecord
  belongs_to :conversation, inverse_of: :participants
  belongs_to :member, -> { with_discarded }, inverse_of: :conversation_participants

  UNREAD = 'conversation_participants.last_read_at IS NULL OR ' \
           'conversation_participants.last_read_at < conversations.last_message_at'

  scope :unread, -> { joins(:conversation).where(UNREAD) }
  scope :kept, -> { where(trashed_at: nil) }

  def unread?
    last_read_at.nil? || last_read_at < conversation.last_message_at
  end

  def trashed?
    trashed_at.present?
  end

  def mark_read
    update!(last_read_at: Time.current) if unread?
  end

  def trash
    update!(trashed_at: Time.current)
  end

  def restore
    update!(trashed_at: nil)
  end
end
