# frozen_string_literal: true

require 'rails_helper'

describe Conversation do
  let(:sender) { create(:member) }
  let(:recipient) { create(:member) }

  describe '.start' do
    subject(:conversation) { described_class.start(sender:, recipients: recipient, subject: 'Spare seeds?', body: 'Do you have any?') }

    it 'is saved' do
      expect(conversation).to be_persisted
    end

    it 'has the subject' do
      expect(conversation.subject).to eq 'Spare seeds?'
    end

    it 'has the first message' do
      expect(conversation.messages.map(&:body)).to eq ['Do you have any?']
    end

    it 'has both members in it' do
      expect(conversation.members).to contain_exactly(sender, recipient)
    end

    it 'is read by the sender' do
      expect(conversation.participant_for(sender)).not_to be_unread
    end

    it 'is unread by the recipient' do
      expect(conversation.participant_for(recipient)).to be_unread
    end

    it 'is as new as its message' do
      expect(conversation.last_message_at).to eq conversation.messages.first.created_at
    end

    context 'with a topic' do
      subject(:conversation) { described_class.start(sender:, recipients: recipient, subject: 'Seeds', body: 'Hi', topic: seed) }

      let(:seed) { create(:seed, owner: recipient) }

      it 'is about the topic' do
        expect(conversation.topic).to eq seed
      end
    end

    context 'when the recipient has blocked the sender' do
      before { recipient.blocks.create!(blocked: sender) }

      it 'is not saved' do
        expect(conversation).not_to be_persisted
      end

      it 'says why' do
        expect(conversation.messages.first.errors[:base]).to be_present
      end

      it 'sends no message' do
        expect { conversation }.not_to change(Message, :count)
      end
    end

    context 'without a body' do
      subject(:conversation) { described_class.start(sender:, recipients: recipient, subject: 'Hello', body: '') }

      it 'is not saved' do
        expect(conversation).not_to be_persisted
      end
    end

    context 'without a subject' do
      subject(:conversation) { described_class.start(sender:, recipients: recipient, subject: ' ', body: 'Hello') }

      it 'is not saved' do
        expect(conversation).not_to be_persisted
      end
    end
  end

  describe '.kept_by and .trashed_by' do
    let!(:conversation) { create(:conversation, sender:, recipient:) }

    it 'has it for each member in it' do
      expect(described_class.kept_by(recipient)).to eq [conversation]
    end

    it 'does not have it for someone else' do
      expect(described_class.kept_by(create(:member))).to be_empty
    end

    it 'has it in the trash once it is put there' do
      conversation.participant_for(recipient).trash
      expect(described_class.trashed_by(recipient)).to eq [conversation]
    end

    it 'does not have it with the others once it is in the trash' do
      conversation.participant_for(recipient).trash
      expect(described_class.kept_by(recipient)).to be_empty
    end

    it 'leaves it with the sender when the recipient trashes it' do
      conversation.participant_for(recipient).trash
      expect(described_class.kept_by(sender)).to eq [conversation]
    end
  end

  describe '#reply' do
    let(:conversation) { create(:conversation, sender:, recipient:) }

    it 'adds a message' do
      expect { conversation.reply(sender: recipient, body: 'Yes!') }.to change { conversation.messages.count }.by(1)
    end

    it 'makes the conversation unread by the other' do
      conversation.participant_for(sender).mark_read
      conversation.reply(sender: recipient, body: 'Yes!')
      expect(conversation.participant_for(sender).reload).to be_unread
    end

    it 'is read by the one who replied' do
      conversation.reply(sender: recipient, body: 'Yes!')
      expect(conversation.participant_for(recipient).reload).not_to be_unread
    end

    it 'puts it back with a member who had trashed it' do
      conversation.participant_for(sender).trash
      conversation.reply(sender: recipient, body: 'Yes!')
      expect(conversation.participant_for(sender).reload).not_to be_trashed
    end

    it 'puts it back with the one who replies, if they had trashed it' do
      conversation.participant_for(recipient).trash
      conversation.reply(sender: recipient, body: 'Yes!')
      expect(conversation.participant_for(recipient).reload).not_to be_trashed
    end

    it 'is refused from someone not in it' do
      expect(conversation.reply(sender: create(:member), body: 'Hello')).not_to be_persisted
    end
  end

  describe '#others' do
    let(:conversation) { create(:conversation, sender:, recipient:) }

    it 'is the members besides the one asked about' do
      expect(conversation.others(sender)).to eq [recipient]
    end
  end
end
