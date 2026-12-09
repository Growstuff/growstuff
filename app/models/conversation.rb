# frozen_string_literal: true

# Private messages between members about one thing: a subject, the members in it and the messages they have sent.
# What it is about, if it is about something such as a seed, is its topic.
class Conversation < ApplicationRecord
  SUBJECT_MAX = 255

  belongs_to :topic, polymorphic: true, optional: true
  # Saved before the messages, so that a first message finds the members it is for.
  has_many :participants, class_name: 'ConversationParticipant', dependent: :destroy, inverse_of: :conversation
  has_many :messages, -> { order(:created_at, :id) }, dependent: :destroy, inverse_of: :conversation
  # For a list of conversations, which says what the last one said.
  has_one :last_message, -> { order(created_at: :desc, id: :desc) }, class_name: 'Message', inverse_of: false, dependent: nil
  has_many :members, through: :participants

  validates :subject, presence: true, length: { maximum: SUBJECT_MAX }
  validates :last_message_at, presence: true

  scope :newest_first, -> { order(last_message_at: :desc, id: :desc) }

  # What a member sees: the conversations they are in, and have not put in the trash.
  scope :for, ->(member) { joins(:participants).where(conversation_participants: { member_id: member.id }) }
  scope :kept_by, ->(member) { self.for(member).where(conversation_participants: { trashed_at: nil }) }
  scope :trashed_by, ->(member) { self.for(member).where.not(conversation_participants: { trashed_at: nil }) }

  # The conversation a member starts with others, and its first message. It is not saved if the message is not
  # allowed, for instance because one of them has blocked the sender, and says why.
  def self.start(sender:, recipients:, subject:, body:, topic: nil)
    now = Time.current
    conversation = new(subject: subject.to_s.strip, topic:, last_message_at: now)
    ([sender] + Array(recipients)).uniq.each do |member|
      conversation.participants.build(member:, last_read_at: (now if member == sender))
    end
    conversation.messages.build(sender:, body:, created_at: now)
    transaction { conversation.save || raise(ActiveRecord::Rollback) }
    conversation
  end

  # Add a message from a member who is in it.
  def reply(sender:, body:)
    messages.create(sender:, body:)
  end

  def participant_for(member)
    participants.find { |participant| participant.member_id == member.id }
  end

  def participant?(member)
    members.exists?(member.id)
  end

  def others(member)
    members.where.not(id: member.id)
  end

  def to_s
    subject
  end
end
