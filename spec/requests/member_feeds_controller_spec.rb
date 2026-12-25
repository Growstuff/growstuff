# frozen_string_literal: true

require 'rails_helper'

describe MemberFeedsController do
  let(:member) { create(:member, login_name: 'shiny') }

  before do
    Rails.cache.clear
    create_list(:planting, Neighbours::FEED_EVENTS + 3, owner: member, garden: member.gardens.first, planted_at: Date.new(2026, 10, 12))
  end

  context 'when nobody is signed in' do
    before { get member_feed_path(member, offset: 0) }

    it { expect(response).to have_http_status(:ok) }

    it 'sends their activity' do
      expect(response.parsed_body['html']).to include('shiny')
    end

    it 'says where the next chunk is' do
      expect(response.parsed_body['next']).to eq member_feed_path(member, offset: Neighbours::FEED_EVENTS, after: '2026-10-12')
    end
  end

  context 'with a member who does not exist' do
    it 'is not found' do
      get member_feed_path('nobody-here')
      expect(response).to have_http_status(:not_found)
    end
  end
end
