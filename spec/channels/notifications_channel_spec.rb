# frozen_string_literal: true

require 'rails_helper'

describe NotificationsChannel do
  let(:member) { create(:member) }

  describe '#subscribed' do
    before do
      stub_connection current_member: member
      subscribe
    end

    it 'is confirmed' do
      expect(subscription).to be_confirmed
    end

    it 'streams for the member' do
      expect(subscription).to have_stream_for(member)
    end
  end

  describe '.payload_for' do
    subject(:payload) { described_class.payload_for(member) }

    context 'with a notification unread' do
      before { create(:comment, commentable: create(:post, author: member)) }

      it 'counts it' do
        expect(payload[:unread]).to eq 1
      end

      it 'says so for a screen reader' do
        expect(payload[:label]).to eq '1 unread notification'
      end
    end

    context 'without one' do
      it 'has none' do
        expect(payload[:unread]).to eq 0
      end

      it 'has nothing to say' do
        expect(payload[:label]).to be_nil
      end
    end
  end

  describe '.update' do
    it 'tells the member' do
      expect { described_class.update(member) }.to have_broadcasted_to(member).from_channel(described_class)
    end
  end
end
