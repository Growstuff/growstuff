# frozen_string_literal: true

require 'rails_helper'

describe ApplicationCable::Connection do
  let(:member) { create(:member) }

  context 'when a member is signed in' do
    before { connect '/cable', env: { 'warden' => instance_double(Warden::Proxy, user: member) } }

    it 'connects as them' do
      expect(connection.current_member).to eq member
    end
  end

  context 'when nobody is signed in' do
    it 'is turned away' do
      expect { connect '/cable', env: { 'warden' => instance_double(Warden::Proxy, user: nil) } }.to have_rejected_connection
    end
  end
end
