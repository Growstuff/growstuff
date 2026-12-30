# frozen_string_literal: true

require 'rails_helper'

describe RegistrationsController, '#update' do
  let(:member) { create(:member, bio: 'Hello') }

  before { sign_in member }

  context 'with a profile' do
    before { put member_registration_path, params: { member: { bio: 'Hello again', location: 'somewhere over the rainbow' } } }

    it 'saves the rest of the profile' do
      expect(member.reload.bio).to eq('Hello again')
    end

    it 'does not take a location typed in' do
      expect(member.reload.location).to be_blank
    end
  end

  context 'with a new email' do
    let(:email) { 'new@example.com' }

    it 'asks for the current password' do
      put member_registration_path, params: { member: { email: } }
      expect(member.reload.unconfirmed_email).to be_nil
    end

    it 'does not take a wrong password' do
      put member_registration_path, params: { member: { email:, current_password: 'not it' } }
      expect(member.reload.unconfirmed_email).to be_nil
    end

    it 'takes it with the current password' do
      put member_registration_path, params: { member: { email:, current_password: member.password } }
      expect(member.reload.unconfirmed_email).to eq email
    end
  end

  context 'with the same email' do
    it 'does not need the password' do
      put member_registration_path, params: { member: { email: member.email.upcase, send_planting_reminder: '0' } }
      expect(member.reload.send_planting_reminder).to be false
    end
  end

  context 'with an email removed' do
    it 'asks for the current password' do
      put member_registration_path, params: { member: { email: '' } }
      expect(member.reload.email).to be_present
    end
  end

  context 'when the member has never had a password' do
    let(:member) { create(:member, settings: { 'password_set' => false }) }

    it 'takes a new email without one' do
      put member_registration_path, params: { member: { email: 'new@example.com' } }
      expect(member.reload.unconfirmed_email).to eq 'new@example.com'
    end
  end
end
