# frozen_string_literal: true

require 'rails_helper'

describe LegacyNotificationMover, :legacy_mailbox do
  subject(:move) { described_class.new(batch_size:, out: StringIO.new).run }

  let(:batch_size) { 500 }
  let(:owner) { create(:member) }
  let(:other) { create(:member) }
  let(:post) { create(:post, author: owner) }
  let(:subject_line) { "#{other} commented on #{post.subject}" }
  let(:connection) { ApplicationRecord.connection }
  let(:notification) { owner.notifications.first }

  # The old table, which has no model any more.
  let(:legacy_class) do
    Class.new(ApplicationRecord) do
      self.table_name = 'notifications'
    end
  end

  # A notification as it was sent before: a row in the old table and a message in the inbox.
  def sent_before(sender:, recipient:, subject:, notifiable:, message: true)
    legacy_class.create!(sender_id: sender.id, recipient_id: recipient.id, subject:, body: 'body',
                         notifiable_type: notifiable.class.name, notifiable_id: notifiable.id, read: false)
    legacy_send(sender:, recipient:, subject:, body: 'body') if message
  end

  def old_rows
    connection.select_value('SELECT COUNT(*) FROM notifications')
  end

  # What comments, mentions and follows make now, which these are the old versions of.
  def forget_new_notifications
    Noticed::Notification.delete_all
    Noticed::Event.delete_all
  end

  context 'with a comment that was sent as a message' do
    let!(:comment) { create(:comment, commentable: post, author: other, body: 'Nice') }

    before do
      forget_new_notifications
      sent_before(sender: other, recipient: owner, subject: subject_line, notifiable: post)
    end

    it 'makes a notification' do
      expect { move }.to change { owner.notifications.count }.by(1)
    end

    it 'is a comment' do
      move
      expect(notification.kind).to eq 'comment'
    end

    it 'says who commented' do
      move
      expect(notification.actor).to eq other
    end

    it 'finds the comment' do
      move
      expect(notification.comment).to eq comment
    end

    it 'is about what was commented on' do
      move
      expect(notification.event.record).to eq post
    end

    it 'is unread, as the message was' do
      move
      expect(notification).to be_unread
    end

    it 'takes the message out of the inbox' do
      expect { move }.to change { legacy_box_count(owner, 'inbox') }.by(-1)
    end

    it "takes the message out of the sender's sent messages" do
      expect { move }.to change { legacy_box_count(other, 'sentbox') }.by(-1)
    end

    it 'deletes the old row' do
      expect { move }.to change { old_rows }.by(-1)
    end

    it 'counts what it moved' do
      expect(move).to eq 1
    end

    it 'does not move them a second time' do
      move
      expect(described_class.new(out: StringIO.new).run).to eq 0
    end
  end

  context 'when the message had been read' do
    before do
      create(:comment, commentable: post, author: other)
      forget_new_notifications
      conversation_id = sent_before(sender: other, recipient: owner, subject: subject_line, notifiable: post)
      legacy_mark_read(conversation_id, owner)
    end

    it 'is read' do
      move
      expect(notification).to be_read
    end
  end

  context 'when there is no message for it' do
    before do
      create(:comment, commentable: post, author: other)
      forget_new_notifications
      sent_before(sender: other, recipient: owner, subject: subject_line, notifiable: post, message: false)
    end

    it 'is kept, as read' do
      move
      expect(notification).to be_read
    end

    it 'deletes the old row' do
      expect { move }.to change { old_rows }.by(-1)
    end
  end

  context 'when the message was deleted by the member' do
    before do
      create(:comment, commentable: post, author: other)
      forget_new_notifications
      conversation_id = sent_before(sender: other, recipient: owner, subject: subject_line, notifiable: post)
      legacy_trash(conversation_id, owner)
    end

    it 'is left out' do
      expect { move }.not_to(change { owner.notifications.count })
    end

    it 'deletes the old row' do
      expect { move }.to change { old_rows }.by(-1)
    end
  end

  context 'when the message was replied to' do
    before do
      create(:comment, commentable: post, author: other)
      forget_new_notifications
      conversation_id = sent_before(sender: other, recipient: owner, subject: subject_line, notifiable: post)
      legacy_reply(conversation_id, sender: owner, recipients: [other], body: 'Thanks')
    end

    it 'stays in the inbox' do
      expect { move }.not_to(change { legacy_box_count(owner, 'inbox') })
    end

    it 'is still a notification' do
      expect { move }.to change { owner.notifications.count }.by(1)
    end
  end

  context 'with a real message that no notification made' do
    before { legacy_send(sender: other, recipient: owner, subject: 'Seeds', body: 'Want some seeds?') }

    it 'stays in the inbox' do
      expect { move }.not_to(change { legacy_box_count(owner, 'inbox') })
    end
  end

  context 'with a new follower' do
    let!(:follow) { create(:follow, follower: other, followed: owner) }

    before do
      forget_new_notifications
      sent_before(sender: other, recipient: owner, subject: "#{other.login_name} is now following you", notifiable: follow)
    end

    it 'is a follow' do
      move
      expect(notification.kind).to eq 'follow'
    end

    it 'says who followed' do
      move
      expect(notification.actor).to eq other
    end
  end

  context 'with a mention' do
    let(:mentioning) { create(:post, author: other, body: "Hello @#{owner.login_name}") }

    before do
      mentioning
      forget_new_notifications
      sent_before(sender: other, recipient: owner, subject: "#{other} mentioned you in their post Hello", notifiable: mentioning)
    end

    it 'is a mention' do
      move
      expect(notification.kind).to eq 'mention'
    end

    it 'is about the post' do
      move
      expect(notification.event.record).to eq mentioning
    end
  end

  context 'when two members are mentioned in the same post' do
    let(:second_recipient) { create(:member) }
    let(:mentioning) { create(:post, author: other, body: "Hello @#{owner.login_name} @#{second_recipient.login_name}") }
    let(:mention_subject) { "#{other} mentioned you in their post Hello" }

    before do
      forget_new_notifications
      first_conversation = sent_before(sender: other, recipient: owner, subject: mention_subject, notifiable: mentioning)
      sent_before(sender: other, recipient: second_recipient, subject: mention_subject, notifiable: mentioning)
      legacy_mark_read(first_conversation, owner)
    end

    it 'keeps the second member’s notification unread' do
      move
      expect(second_recipient.notifications.first).to be_unread
    end

    it 'removes the second member’s matched message' do
      expect { move }.to change { legacy_box_count(second_recipient, 'inbox') }.by(-1)
    end
  end

  context 'when what it was about has gone' do
    before do
      create(:comment, commentable: post, author: other)
      forget_new_notifications
      sent_before(sender: other, recipient: owner, subject: subject_line, notifiable: post)
      post.destroy
    end

    it 'is left out' do
      expect { move }.not_to(change { owner.notifications.count })
    end

    it 'deletes the old row' do
      expect { move }.to change { old_rows }.by(-1)
    end
  end

  context 'with more than a batch' do
    let(:batch_size) { 2 }

    before do
      3.times do
        post = create(:post, author: owner)
        create(:comment, commentable: post, author: other)
        sent_before(sender: other, recipient: owner, subject: "#{other} commented on #{post.subject}", notifiable: post)
      end
      forget_new_notifications
    end

    it 'moves them all' do
      expect(move).to eq 3
    end
  end
end
