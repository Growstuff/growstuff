# frozen_string_literal: true

# Private messages as Mailboxer kept them, written straight into its tables, for the specs of what moves them. The
# gem itself is gone, so these tables have no models.
module LegacyMailbox
  def legacy_connection
    ApplicationRecord.connection
  end

  # A message in a new conversation, as `send_message` made it. Returns the conversation's id.
  def legacy_send(sender:, recipient:, subject:, body:, notified: nil, at: Time.current) # rubocop:disable Metrics/ParameterLists
    conversation_id = legacy_insert('mailboxer_conversations', subject:, created_at: at, updated_at: at)
    legacy_message(conversation_id:, sender:, recipients: [recipient], subject:, body:, notified:, at:)
    conversation_id
  end

  # A reply in the conversation, which the sender has read and the others have not.
  def legacy_reply(conversation_id, sender:, recipients:, body:, at: Time.current)
    subject = legacy_connection.select_value("SELECT subject FROM mailboxer_conversations WHERE id = #{conversation_id.to_i}")
    legacy_message(conversation_id:, sender:, recipients:, subject:, body:, at:)
  end

  def legacy_mark_read(conversation_id, member)
    legacy_update_receipts(conversation_id, member, 'is_read = TRUE')
  end

  def legacy_trash(conversation_id, member)
    legacy_update_receipts(conversation_id, member, 'trashed = TRUE')
  end

  # How many conversations a member has in a box, as Mailboxer's `mailbox.inbox` counted them.
  def legacy_box_count(member, box)
    legacy_connection.select_value(<<~SQL.squish).to_i
      SELECT COUNT(DISTINCT n.conversation_id) FROM mailboxer_receipts r
      JOIN mailboxer_notifications n ON n.id = r.notification_id
      WHERE r.receiver_id = #{member.id.to_i} AND r.mailbox_type = '#{box}' AND r.trashed = FALSE AND r.deleted = FALSE
    SQL
  end

  private

  def legacy_message(conversation_id:, sender:, recipients:, subject:, body:, notified: nil, at: Time.current) # rubocop:disable Metrics/ParameterLists
    id = legacy_insert('mailboxer_notifications', type: 'Mailboxer::Message', conversation_id:, sender_id: sender.id,
                                                  sender_type: 'Member', subject:, body:, notified_object_id: notified&.id,
                                                  notified_object_type: notified&.class&.name, created_at: at, updated_at: at)
    legacy_receipt(id, sender, 'sentbox', read: true, at:)
    recipients.each { |recipient| legacy_receipt(id, recipient, 'inbox', read: false, at:) }
    id
  end

  def legacy_receipt(notification_id, member, box, read:, at:)
    legacy_insert('mailboxer_receipts', notification_id:, receiver_id: member.id, receiver_type: 'Member', mailbox_type: box,
                                        is_read: read, trashed: false, deleted: false, is_delivered: true, created_at: at, updated_at: at)
  end

  def legacy_update_receipts(conversation_id, member, assignment)
    legacy_connection.execute(<<~SQL.squish)
      UPDATE mailboxer_receipts SET #{assignment} WHERE receiver_id = #{member.id.to_i} AND notification_id IN
        (SELECT id FROM mailboxer_notifications WHERE conversation_id = #{conversation_id.to_i})
    SQL
  end

  def legacy_insert(table, **values)
    values = values.compact
    columns = values.keys.join(', ')
    list = values.values.map { |value| legacy_connection.quote(value) }.join(', ')
    legacy_connection.select_value("INSERT INTO #{table} (#{columns}) VALUES (#{list}) RETURNING id")
  end
end

RSpec.configure { |config| config.include LegacyMailbox, :legacy_mailbox }
