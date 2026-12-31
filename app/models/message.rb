# frozen_string_literal: true

# One message in a conversation, sent by a member in it. It is read by the others when they open the conversation,
# is emailed to those who want emails, and puts the conversation back out of the trash for those who had deleted it.
class Message < ApplicationRecord
  BODY_MAX = 32_000

  belongs_to :conversation, inverse_of: :messages
  belongs_to :sender, -> { with_discarded }, class_name: 'Member', inverse_of: false

  validates :body, presence: true, length: { maximum: BODY_MAX }
  validate :sender_is_in_the_conversation
  validate :recipients_have_not_blocked_sender

  before_create :keep_conversation_current
  after_create_commit :email_the_others

  # Those who were sent it: the others in the conversation.
  def recipients
    conversation.members.where.not(id: sender_id)
  end

  private

  def sender_is_in_the_conversation
    return if sender.nil? || conversation.nil?
    return if conversation.participants.any? { |participant| participant.member_id == sender.id }

    errors.add(:sender, :not_in_conversation)
  end

  def recipients_have_not_blocked_sender
    return if sender.nil? || conversation.nil?
    return unless conversation.participants.any? do |participant|
      participant.member_id != sender.id && participant.member.already_blocking?(sender)
    end

    errors.add(:base, :blocked)
  end

  # The conversation is as new as its last message. The sender has read it, as they wrote it, and everyone has
  # it back in their messages if they had deleted it.
  def keep_conversation_current
    conversation.lock!
    self.created_at = Time.current
    conversation.update!(last_message_at: created_at)
    conversation.participants.each do |participant|
      participant.last_read_at = created_at if participant.member_id == sender_id
      participant.trashed_at = nil
      participant.save! if participant.changed?
    end
  end

  def email_the_others
    recipients.where(send_notification_email: true).find_each do |member|
      NotifierMailer.with(message: self, recipient: member).new_message.deliver_later if member.email.present?
    end
  end
end
