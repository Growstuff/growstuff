# frozen_string_literal: true

require 'rails_helper'

describe Message do
  include ActiveJob::TestHelper

  let(:sender) { create(:member) }
  let(:recipient) { create(:member) }
  let(:conversation) { create(:conversation, sender:, recipient:) }

  before { ActionMailer::Base.deliveries.clear }

  describe 'validations' do
    it 'needs a body' do
      expect(build(:message, conversation:, sender:, body: ' ')).not_to be_valid
    end

    it 'has a body of a sensible size' do
      expect(build(:message, conversation:, sender:, body: 'a' * (described_class::BODY_MAX + 1))).not_to be_valid
    end

    it 'must be from someone in the conversation' do
      expect(build(:message, conversation:, sender: create(:member))).not_to be_valid
    end

    it 'cannot be sent to someone who has blocked the sender' do
      conversation
      recipient.blocks.create!(blocked: sender)
      expect(build(:message, conversation:, sender:)).not_to be_valid
    end

    it 'can be sent by someone who has blocked the other' do
      sender.blocks.create!(blocked: recipient)
      expect(build(:message, conversation:, sender:)).to be_valid
    end
  end

  describe '#recipients' do
    it 'is the others in the conversation' do
      expect(build(:message, conversation:, sender:).recipients).to eq [recipient]
    end
  end

  describe 'creating a reply' do
    it 'keeps the last message time aligned with the new message' do
      message = conversation.messages.create!(sender:, body: 'Another message', created_at: 1.day.ago)

      expect(conversation.reload.last_message_at).to eq message.created_at
    end

    it 'marks the reply unread for a recipient who read a newer message' do
      conversation.participant_for(recipient).update!(last_read_at: Time.current)
      conversation.messages.create!(sender:, body: 'Another message', created_at: 1.day.ago)

      expect(conversation.participant_for(recipient).reload).to be_unread
    end
  end

  describe 'emailing' do
    let(:mail) { ActionMailer::Base.deliveries.last }

    context 'when the recipient wants emails' do
      before { perform_enqueued_jobs { conversation.reply(sender:, body: 'Are you there?') } }

      it 'is sent to them' do
        expect(mail.to).to eq [recipient.email]
      end

      it 'says who it is from' do
        expect(mail.subject).to include sender.login_name
      end

      it 'says what it is about' do
        expect(mail.subject).to include conversation.subject
      end

      it 'has the message' do
        expect(mail.body.encoded).to include 'Are you there?'
      end

      it 'links to the conversation' do
        expect(mail.body.encoded).to include "/conversations/#{conversation.id}"
      end
    end

    context 'when the recipient has turned emails off' do
      let(:recipient) { create(:no_email_notifications_member) }

      it 'sends none' do
        conversation
        expect do
          perform_enqueued_jobs { conversation.reply(sender:, body: 'Hello') }
        end.not_to(change { ActionMailer::Base.deliveries.count })
      end
    end

    it 'does not email the sender' do
      perform_enqueued_jobs { conversation.reply(sender:, body: 'Hello') }
      expect(ActionMailer::Base.deliveries.flat_map(&:to)).not_to include sender.email
    end

    it 'is sent for the first message of a conversation' do
      expect do
        perform_enqueued_jobs { Conversation.start(sender:, recipients: recipient, subject: 'Hi', body: 'Hello') }
      end.to change { ActionMailer::Base.deliveries.count }.by(1)
    end
  end
end
