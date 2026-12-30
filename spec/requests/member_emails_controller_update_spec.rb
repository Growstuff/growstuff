# frozen_string_literal: true

require 'rails_helper'

describe MemberEmailsController, '#update' do
  before do
    sign_in member
    patch member_email_path, params: { member: { email: 'new@example.com' } }
  end

  context 'when the member has no email' do
    let(:member) { create(:member, email: nil, email_optional: true) }

    it 'takes one' do
      expect(member.reload.unconfirmed_email).to eq 'new@example.com'
    end
  end

  context 'when the member has an email' do
    let(:member) { create(:member) }

    it 'leaves it alone' do
      expect(member.reload.unconfirmed_email).to be_nil
    end

    it 'sends them to their settings' do
      expect(response).to redirect_to edit_member_registration_path(anchor: 'email')
    end
  end
end
