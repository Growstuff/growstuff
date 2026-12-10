# frozen_string_literal: true

require 'rails_helper'

describe ConversationParticipant do
  let(:conversation) { create(:conversation) }
  let(:recipient) { conversation.messages.first.recipients.first }
  let(:participant) { conversation.participant_for(recipient) }

  describe '.unread' do
    it 'has those who have not read the last message' do
      expect(described_class.unread.where(conversation:)).to eq [participant]
    end

    it 'does not have those who have' do
      participant.mark_read
      expect(described_class.unread.where(conversation:)).to be_empty
    end
  end

  describe '#mark_read' do
    it 'reads it' do
      participant.mark_read
      expect(participant).not_to be_unread
    end

    it 'is unread again by a later message' do
      participant.mark_read
      conversation.reply(sender: conversation.members.first, body: 'Another')
      expect(participant.reload).to be_unread
    end
  end

  describe '#trash and #restore' do
    it 'puts it in the trash' do
      participant.trash
      expect(participant).to be_trashed
    end

    it 'takes it out again' do
      participant.trash
      participant.restore
      expect(participant).not_to be_trashed
    end
  end

  it 'is only once for a member in a conversation' do
    expect { described_class.create!(conversation:, member: recipient) }.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
