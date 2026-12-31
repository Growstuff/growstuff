# frozen_string_literal: true

# Comments, mentions and new followers used to be sent as messages, so they filled people's inboxes. They are now
# notifications, shown under the bell. This turns the ones already sent into notifications and takes their
# messages out of the inbox. Run it with `rails notifications:move_to_noticed`.
#
# The old notifications table has a row for each one sent, and the message it made is found by who sent it, its
# subject and when. A notification is read if the message was. One whose message was deleted is left out, and one
# with no message is kept as read. A message that was replied to is a conversation, so it stays in the inbox.
#
# It does a batch at a time, and each batch is kept or undone as a whole, with the old rows it moved deleted in it.
# So it can be stopped at any time and run again to carry on from where it was.
class LegacyNotificationMover
  BATCH_SIZE = 500
  TOPIC_TYPES = (Comment::COMMENTABLE_TYPES + %w(Follow)).freeze

  MATCH = <<~SQL.squish
    SELECT n.id, n.sender_id, n.recipient_id, n.notifiable_type, n.notifiable_id, n.subject, n.created_at,
           m.conversation_id, m.is_read, m.trashed,
           (SELECT COUNT(*) FROM mailboxer_notifications x WHERE x.conversation_id = m.conversation_id) AS messages
    FROM notifications n
    LEFT JOIN LATERAL (
      SELECT m.conversation_id, r.is_read, r.trashed FROM mailboxer_notifications m
      JOIN mailboxer_receipts r ON r.notification_id = m.id AND r.receiver_id = n.recipient_id
        AND r.receiver_type = 'Member' AND r.mailbox_type = 'inbox'
      WHERE m.type = 'Mailboxer::Message' AND m.sender_id = n.sender_id AND m.subject = n.subject
        AND m.created_at BETWEEN n.created_at - interval '1 minute' AND n.created_at + interval '1 minute'
      ORDER BY m.id LIMIT 1
    ) m ON TRUE
    WHERE n.id > %<last>d
    ORDER BY n.id
    LIMIT %<limit>d
  SQL

  def initialize(batch_size: BATCH_SIZE, out: $stdout)
    @batch_size = batch_size
    @out = out
  end

  # How many of the old notifications it dealt with.
  def run
    last = 0
    total = 0
    loop do
      rows = connection.select_all(format(MATCH, last:, limit: @batch_size)).to_a
      break if rows.empty?

      ApplicationRecord.transaction { move(rows) }
      total += rows.size
      last = rows.last['id']
      @out.puts "Moved #{total} notifications"
    end
    total
  end

  private

  def connection
    ApplicationRecord.connection
  end

  def move(rows)
    @members = Member.with_discarded.where(id: rows.flat_map { |row| row.values_at('sender_id', 'recipient_id') }).pluck(:id).to_set
    @topics = load_topics(rows)
    @comments = load_comments(rows)
    rows.each { |row| move_one(row) }
    ids = rows.pluck('id')
    connection.execute("DELETE FROM notifications WHERE id IN (#{ids.join(',')})")
    remove_messages(rows.select { |row| row['conversation_id'] && row['messages'] == 1 }.pluck('conversation_id'))
  end

  def move_one(row)
    return if row['trashed']

    event = event_for(row)
    return unless event

    event.notifications.build(type: "#{event.class.name}::Notification", recipient_type: 'Member',
                              recipient_id: row['recipient_id'], created_at: row['created_at'],
                              updated_at: row['created_at'], read_at: (row['created_at'] if read?(row)))
    event.save!
  end

  # Read when its message was, and when it has no message left: it is old news.
  def read?(row)
    row['is_read'].nil? || row['is_read']
  end

  def event_for(row)
    return unless @members.include?(row['recipient_id'])

    topic = @topics[[row['notifiable_type'], row['notifiable_id']]]
    return unless topic

    attributes = { actor_id: (row['sender_id'] if @members.include?(row['sender_id'])),
                   created_at: row['created_at'], updated_at: row['created_at'], notifications_count: 0 }
    if topic.is_a?(Follow)
      FollowNotifier.new(record: topic.followed, params: { follow: topic }, **attributes)
    elsif row['subject'].to_s.include?('mentioned you in')
      MentionNotifier.new(record: topic, **attributes)
    else
      CommentNotifier.new(record: topic, params: { comment: comment_for(topic, row) }, **attributes)
    end
  end

  # The notification does not say which comment, so it is the one by the same person nearest in time.
  def comment_for(topic, row)
    @comments[[topic.class.name, topic.id, row['sender_id']]]&.min_by { |comment| (comment.created_at - row['created_at']).abs }
  end

  def load_topics(rows)
    rows.group_by { |row| row['notifiable_type'] }.slice(*TOPIC_TYPES).flat_map do |type, group|
      scope = type.constantize.unscoped.where(id: group.pluck('notifiable_id'))
      scope = scope.includes(:followed) if type == 'Follow'
      scope.map { |record| [[type, record.id], record] }
    end.to_h
  end

  def load_comments(rows)
    comments = rows.group_by { |row| row['notifiable_type'] }.slice(*Comment::COMMENTABLE_TYPES).flat_map do |type, group|
      Comment.where(commentable_type: type, commentable_id: group.pluck('notifiable_id')).to_a
    end
    comments.group_by { |comment| [comment.commentable_type, comment.commentable_id, comment.author_id] }
  end

  def remove_messages(conversation_ids)
    return if conversation_ids.empty?

    list = conversation_ids.uniq.map(&:to_i).join(',')
    connection.execute "DELETE FROM mailboxer_receipts WHERE notification_id IN " \
                       "(SELECT id FROM mailboxer_notifications WHERE conversation_id IN (#{list}))"
    connection.execute "DELETE FROM mailboxer_notifications WHERE conversation_id IN (#{list})"
    connection.execute "DELETE FROM mailboxer_conversation_opt_outs WHERE conversation_id IN (#{list})"
    connection.execute "DELETE FROM mailboxer_conversations WHERE id IN (#{list})"
  end
end
