# frozen_string_literal: true

require 'rails_helper'

describe 'Conversations' do
  let(:member) { create(:member) }
  let(:other) { create(:member) }
  let!(:conversation) { create(:conversation, sender: other, recipient: member, subject: 'Spare seeds?') }
  let(:participant) { conversation.participant_for(member) }

  describe 'GET index' do
    context 'when signed out' do
      before { get conversations_path }

      it { expect(response).to redirect_to new_member_session_path }
    end

    context 'when signed in' do
      before { sign_in member }

      it 'shows the island' do
        get conversations_path
        expect(response.parsed_body.css('[data-react-component="PrivateMessages"]').size).to eq 1
      end

      it 'lists their conversations as JSON' do
        get conversations_path(format: :json)
        expect(response.parsed_body['conversations'].pluck('subject')).to eq ['Spare seeds?']
      end

      it 'counts what is unread' do
        get conversations_path(format: :json)
        expect(response.parsed_body['unread']).to eq 1
      end

      it 'leaves out the conversations of others' do
        create(:conversation)
        get conversations_path(format: :json)
        expect(response.parsed_body['conversations'].size).to eq 1
      end

      it 'leaves out the trash' do
        participant.trash
        get conversations_path(format: :json)
        expect(response.parsed_body['conversations']).to be_empty
      end

      it 'lists the trash' do
        participant.trash
        get conversations_path(format: :json, box: 'trash')
        expect(response.parsed_body['conversations'].size).to eq 1
      end
    end
  end

  describe 'GET show' do
    before { sign_in member }

    it 'gives the messages as JSON' do
      get conversation_path(conversation, format: :json)
      expect(response.parsed_body['messages'].pluck('body_html')).to eq ["<p>Hello there</p>\n"]
    end

    it 'marks it as read' do
      expect { get conversation_path(conversation, format: :json) }.to change { participant.reload.unread? }.from(true).to(false)
    end

    it 'shows the island with it open' do
      get conversation_path(conversation)
      expect(response.parsed_body.css('[data-react-component="PrivateMessages"]').first['data-props']).to include('"thread":{')
    end

    context 'when it is not theirs' do
      before { sign_in create(:member) }

      it 'is not found as JSON' do
        get conversation_path(conversation, format: :json)
        expect(response).to have_http_status(:not_found)
      end

      it 'goes back to the list' do
        get conversation_path(conversation)
        expect(response).to redirect_to conversations_path
      end
    end
  end

  describe 'PATCH update' do
    before { sign_in member }

    it 'puts it in the trash' do
      patch conversation_path(conversation, format: :json), params: { trashed: true }
      expect(participant.reload).to be_trashed
    end

    it 'takes it out of the trash' do
      participant.trash
      patch conversation_path(conversation, format: :json), params: { trashed: false }
      expect(participant.reload).not_to be_trashed
    end

    it 'leaves it for the others' do
      patch conversation_path(conversation, format: :json), params: { trashed: true }
      expect(conversation.participant_for(other)).not_to be_trashed
    end
  end

  describe 'DELETE destroy' do
    before { sign_in member }

    it 'puts it in the trash' do
      delete conversation_path(conversation)
      expect(participant.reload).to be_trashed
    end

    it 'does not remove it' do
      expect { delete conversation_path(conversation) }.not_to change(Conversation, :count)
    end
  end
end
