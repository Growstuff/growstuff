# frozen_string_literal: true

require 'rails_helper'

describe LegacyMessageMover, :legacy_mailbox do
  subject(:move) { described_class.new(batch_size:, out: StringIO.new).run }

  let(:batch_size) { 200 }
  let(:sender) { create(:member) }
  let(:recipient) { create(:member) }
  let(:conversation) { Conversation.find_by(mailboxer_conversation_id: old) }
  let(:old) { legacy_send(sender:, recipient:, subject: 'Spare seeds?', body: 'Do you have any seeds?', at: 2.days.ago) }

  def mark_read_by(member)
    legacy_mark_read(old, member)
  end

  def trash_for(member)
    legacy_trash(old, member)
  end

  before { ActionMailer::Base.deliveries.clear }

  context 'with a conversation that has not been read' do
    before { old }

    it 'moves it' do
      expect { move }.to change(Conversation, :count).by(1)
    end

    it 'has the subject' do
      move
      expect(conversation.subject).to eq 'Spare seeds?'
    end

    it 'has the message' do
      move
      expect(conversation.messages.pluck(:body)).to eq ['Do you have any seeds?']
    end

    it 'has the sender of the message' do
      move
      expect(conversation.messages.first.sender).to eq sender
    end

    it 'keeps when it was sent' do
      move
      expect(conversation.messages.first.created_at).to be_within(1.second).of(2.days.ago)
    end

    it 'has both members in it' do
      move
      expect(conversation.members).to contain_exactly(sender, recipient)
    end

    it 'is unread by the recipient' do
      move
      expect(conversation.participant_for(recipient)).to be_unread
    end

    it 'is read by the sender' do
      move
      expect(conversation.participant_for(sender)).not_to be_unread
    end

    it 'is not in the trash' do
      move
      expect(conversation.participant_for(recipient)).not_to be_trashed
    end

    it 'sends no emails' do
      expect { move }.not_to(change { ActionMailer::Base.deliveries.count })
    end

    it 'counts what it moved' do
      expect(move).to eq 1
    end

    it 'does not move it a second time' do
      move
      expect(described_class.new(out: StringIO.new).run).to eq 0
    end

    it 'leaves the old one, so nothing is lost' do
      expect { move }.not_to(change { legacy_connection.select_value('SELECT COUNT(*) FROM mailboxer_conversations') })
    end
  end

  context 'with notifications that have not been moved' do
    before do
      old
      legacy_connection.execute("INSERT INTO notifications (recipient_id, subject) VALUES (#{recipient.id}, 'x')")
    end

    it 'refuses to move anything' do
      expect { move }.to raise_error(described_class::NotificationsNotMoved)
    end
  end

  context 'when the recipient had read it' do
    before do
      old
      mark_read_by(recipient)
    end

    it 'is read by them' do
      move
      expect(conversation.participant_for(recipient)).not_to be_unread
    end
  end

  context 'when it was replied to, and the reply not read' do
    before do
      legacy_reply(old, sender: recipient, recipients: [sender], body: 'Yes, a few')
      mark_read_by(recipient)
    end

    it 'has both messages in order' do
      move
      expect(conversation.messages.pluck(:body)).to eq ['Do you have any seeds?', 'Yes, a few']
    end

    it 'is unread by the sender, who has not read the reply' do
      move
      expect(conversation.participant_for(sender)).to be_unread
    end

    it 'is as new as the reply' do
      move
      expect(conversation.last_message_at).to be_within(1.second).of(conversation.messages.last.created_at)
    end
  end

  context 'when the recipient had put it in the trash' do
    before do
      old
      trash_for(recipient)
    end

    it 'is in their trash' do
      move
      expect(conversation.participant_for(recipient)).to be_trashed
    end

    it 'is not in the sender\'s' do
      move
      expect(conversation.participant_for(sender)).not_to be_trashed
    end
  end

  context 'with a conversation about a seed' do
    let(:seed) { create(:seed, owner: recipient) }
    let(:old) { legacy_send(sender:, recipient:, subject: 'About seeds', body: 'Hello', notified: seed) }

    before { old }

    it 'is about the seed' do
      move
      expect(conversation.topic).to eq seed
    end
  end

  context 'when what it was about has gone' do
    let(:seed) { create(:seed, owner: recipient) }
    let(:old) { legacy_send(sender:, recipient:, subject: 'About seeds', body: 'Hello', notified: seed) }

    before do
      old
      seed.destroy
    end

    it 'is about nothing' do
      move
      expect(conversation.topic).to be_nil
    end
  end

  context 'with more than a batch' do
    let(:batch_size) { 2 }

    before { 3.times { |i| legacy_send(sender:, recipient:, subject: "Subject #{i}", body: 'Hello') } }

    it 'moves them all' do
      expect(move).to eq 3
    end
  end
end
