# frozen_string_literal: true

# Moves private messages from Mailboxer's tables to conversations, which replace it. Run it with
# `rails messages:move_to_conversations`. It is only needed once, and goes with Mailboxer.
#
# Each conversation comes over with its messages, the members in it, whether each has read it and whether each has
# put it in their trash. It sends no emails. It does a batch at a time, each kept or undone as a whole, and a
# conversation that has come over is not moved again, so it can be stopped and run again to carry on.
#
# Many of the old messages are really notifications, which LegacyNotificationMover turns into notifications and
# takes out of the inbox. It has to finish first, or they would come over as private messages.
class LegacyMessageMover
  class NotificationsNotMoved < StandardError; end

  BATCH_SIZE = 200
  TOPIC_TYPES = (Comment::COMMENTABLE_TYPES + %w(Follow)).freeze

  def initialize(batch_size: BATCH_SIZE, out: $stdout)
    @batch_size = batch_size
    @out = out
  end

  # How many conversations it moved.
  def run
    raise NotificationsNotMoved, 'Run notifications:move_to_noticed first.' if notifications_waiting?

    last = 0
    total = 0
    loop do
      rows = connection.select_all(pending(last)).to_a
      break if rows.empty?

      ApplicationRecord.transaction { move(rows) }
      total += rows.size
      last = rows.last['id']
      @out.puts "Moved #{total} conversations"
    end
    total
  end

  private

  def connection
    ApplicationRecord.connection
  end

  def notifications_waiting?
    connection.select_value('SELECT 1 FROM notifications LIMIT 1').present?
  end

  def pending(last)
    <<~SQL.squish
      SELECT c.id, c.subject, c.created_at, c.updated_at FROM mailboxer_conversations c
      WHERE c.id > #{last.to_i}
        AND NOT EXISTS (SELECT 1 FROM conversations x WHERE x.mailboxer_conversation_id = c.id)
      ORDER BY c.id LIMIT #{@batch_size.to_i}
    SQL
  end

  def move(rows)
    ids = rows.pluck('id')
    messages = fetch("SELECT id, conversation_id, sender_id, body, created_at, notified_object_type, notified_object_id " \
                     "FROM mailboxer_notifications WHERE type = 'Mailboxer::Message' AND conversation_id IN (#{ids.join(',')}) " \
                     'ORDER BY created_at, id').group_by { |message| message['conversation_id'] }
    receipts = fetch("SELECT notification_id, receiver_id, is_read, trashed, deleted, updated_at FROM mailboxer_receipts " \
                     "WHERE receiver_type = 'Member' AND notification_id IN (#{messages.values.flatten.pluck('id').push(0).join(',')})")
      .group_by { |receipt| receipt['notification_id'] }
    member_ids = messages.values.flatten.pluck('sender_id') + receipts.values.flatten.pluck('receiver_id')
    @members = Member.with_discarded.where(id: member_ids).pluck(:id).to_set
    rows.each { |row| move_one(row, messages[row['id']].to_a, receipts) }
  end

  def fetch(sql)
    connection.select_all(sql).to_a
  end

  def move_one(row, messages, receipts)
    messages = messages.select { |message| @members.include?(message['sender_id']) }
    return if messages.empty?

    conversation = Conversation.create!(subject: row['subject'].presence || '(no subject)', last_message_at: messages.last['created_at'],
                                        mailboxer_conversation_id: row['id'], topic: topic_of(messages.first),
                                        created_at: row['created_at'], updated_at: row['updated_at'])
    # Inserted without callbacks, so as to send no emails for messages sent long ago.
    # rubocop:disable Rails/SkipsModelValidations
    Message.insert_all!(messages.map do |message|
      { conversation_id: conversation.id, sender_id: message['sender_id'], body: message['body'].to_s,
        created_at: message['created_at'], updated_at: message['created_at'] }
    end)
    ConversationParticipant.insert_all!(participants(conversation, messages, receipts))
    # rubocop:enable Rails/SkipsModelValidations
  end

  # What it is about, if it still exists and is something that can be.
  def topic_of(message)
    type = message['notified_object_type']
    return unless TOPIC_TYPES.include?(type)

    type.constantize.unscoped.find_by(id: message['notified_object_id'])
  end

  def participants(conversation, messages, receipts)
    member_ids = (messages.pluck('sender_id') + messages.flat_map { |message| receipts[message['id']].to_a.pluck('receiver_id') }).uniq
    member_ids.select { |id| @members.include?(id) }.map do |member_id|
      mine = messages.index_with { |message| receipts[message['id']].to_a.select { |receipt| receipt['receiver_id'] == member_id } }
      { conversation_id: conversation.id, member_id:, last_read_at: last_read_at(member_id, messages, mine),
        trashed_at: trashed_at(mine, conversation), created_at: conversation.created_at, updated_at: conversation.updated_at }
    end
  end

  # When the last message they had read was. Without one unread, it is all of them; without one read, none.
  def last_read_at(member_id, messages, mine)
    unread = messages.reject { |message| message['sender_id'] == member_id || mine[message].none? { |receipt| !receipt['is_read'] } }
    return messages.last['created_at'] if unread.empty?

    earlier = messages.take_while { |message| message['id'] != unread.first['id'] }
    earlier.last&.fetch('created_at')
  end

  # In their trash when every one of their receipts is, whether trashed or deleted.
  def trashed_at(mine, conversation)
    all = mine.values.flatten
    return if all.empty? || !all.all? { |receipt| receipt['trashed'] || receipt['deleted'] }

    all.pluck('updated_at').max || conversation.last_message_at
  end
end
