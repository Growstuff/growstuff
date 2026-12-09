# frozen_string_literal: true

require 'rails_helper'

describe 'Messages' do
  let(:member) { create(:member) }
  let(:recipient) { create(:member) }
  let(:seed) { create(:seed, owner: recipient, tradable_to: 'locally') }
  let(:subject_line) { "Interested in your #{seed.crop} seeds" }

  describe 'GET new' do
    before { sign_in member }

    context 'when asking about a seed' do
      before { get new_message_path(recipient_id: recipient.id, subject: subject_line, seed_id: seed.id) }

      it { expect(response.body).to include(%(value="#{subject_line}")) }
      it { expect(response.body).to include(seed_path(seed)) }
      it { expect(response.body).to include(%(name="seed_id")) }
    end

    context 'when the seed is not the recipient\'s' do
      let(:seed) { create(:seed, tradable_to: 'locally') }

      before { get new_message_path(recipient_id: recipient.id, seed_id: seed.id) }

      it { expect(response.body).not_to include(%(name="seed_id")) }
    end

    context 'without a seed' do
      before { get new_message_path(recipient_id: recipient.id) }

      it { expect(response.body).not_to include(%(name="seed_id")) }
    end
  end

  describe 'POST create' do
    before { sign_in member }

    let(:params) { { recipient_id: recipient.id, subject: subject_line, body: 'Could I have some?', seed_id: seed.id } }
    let(:conversation) { Conversation.last }

    context 'when asking about a seed' do
      before { post '/messages', params: }

      it { expect(conversation.topic).to eq seed }
      it { expect(conversation.subject).to eq subject_line }
      it { expect(response).to redirect_to conversation_path(conversation) }
    end

    context 'when the seed is not the recipient\'s' do
      let(:seed) { create(:seed, tradable_to: 'locally') }

      before { post '/messages', params: }

      it { expect(conversation.topic).to be_nil }
    end

    context 'without a seed' do
      before { post '/messages', params: params.except(:seed_id) }

      it { expect(conversation.topic).to be_nil }
    end

    context 'with an empty body' do
      before { post '/messages', params: params.merge(body: '') }

      it 'returns a validation failure' do
        expect(response).to have_http_status(:unprocessable_content)
      end

      it 'shows the validation error' do
        expect(Capybara.string(response.body)).to have_content("Body can't be blank")
      end

      it 'does not create a conversation' do
        expect(Conversation.count).to eq 0
      end
    end

    context 'when replying to a conversation' do
      let!(:conversation) { create(:conversation, sender: member, recipient:, subject: 'Seeds') }
      let(:reply_params) { { conversation_id: conversation.id, body: 'A reply' } }

      it 'delivers a participant\'s reply' do
        expect { post '/messages', params: reply_params }.to change { conversation.messages.count }.by(1)
      end

      it 'answers a reply as JSON with the message' do
        post '/messages', params: reply_params, as: :json
        expect(response.parsed_body['body_html']).to eq "<p>A reply</p>\n"
      end

      context 'when a recipient has blocked the sender' do
        before { recipient.blocks.create!(blocked: member) }

        it 'does not deliver the reply' do
          expect { post '/messages', params: reply_params }.not_to change(Message, :count)
        end

        it 'explains why the reply was rejected' do
          post '/messages', params: reply_params, as: :json
          expect(response.parsed_body['errors'].to_sentence).to include('has blocked you')
        end
      end

      context 'when the sender is not a participant' do
        before { sign_in create(:member) }

        it 'rejects the request' do
          post '/messages', params: reply_params
          expect(response).to have_http_status(:forbidden)
        end

        it 'does not create a message' do
          expect { post '/messages', params: reply_params }.not_to change(Message, :count)
        end
      end

      context 'with an empty reply' do
        before { post '/messages', params: reply_params.merge(body: '') }

        it 'goes back to the conversation' do
          expect(response).to redirect_to conversation_path(conversation)
        end

        it 'keeps the original message' do
          expect(conversation.messages.count).to eq 1
        end
      end
    end

    context 'when the recipient has blocked the sender' do
      before { recipient.blocks.create!(blocked: member) }

      it 'does not deliver a message' do
        expect { post '/messages', params: }.not_to change(Message, :count)
      end

      it 'explains why the message was rejected' do
        post '/messages', params: params
        expect(flash[:error]).to include('has blocked you')
      end
    end
  end

  describe 'GET show' do
    let!(:conversation) { create(:conversation, sender: member, recipient:) }

    before { sign_in recipient }

    it 'goes to the conversation at that message' do
      message = conversation.messages.first
      get message_path(message)
      expect(response).to redirect_to conversation_path(conversation, anchor: "message-#{message.id}")
    end

    it 'goes to the list for a message of a conversation they are not in' do
      sign_in create(:member)
      get message_path(conversation.messages.first)
      expect(response).to redirect_to conversations_path
    end
  end

  describe 'a conversation about a topic' do
    let(:conversation) { create(:conversation, sender: member, recipient:, topic:) }

    before do
      sign_in recipient
      get conversation_path(conversation, format: :json)
    end

    context 'when topic is a seed' do
      let(:topic) { seed }

      it { expect(response.parsed_body['topic']).to include('url' => seed_path(seed), 'label' => seed.to_s) }
      it { expect(response.parsed_body['topic']['public_url']).to eq "#{seed_path(seed)}#new-comment" }
    end

    context 'when topic is a post' do
      let(:topic) { create(:post) }

      it { expect(response.parsed_body['topic']['public_url']).to eq "#{post_path(topic)}#new-comment" }
    end

    context 'when topic is a photo' do
      let(:topic) { create(:photo) }

      it { expect(response.parsed_body['topic']['public_url']).to eq "#{photo_path(topic)}#comments" }
    end
  end
end
