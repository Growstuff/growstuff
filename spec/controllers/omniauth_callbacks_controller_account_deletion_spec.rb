# frozen_string_literal: true

require 'rails_helper'

describe OmniauthCallbacksController do
  let(:member) { create(:member) }
  let(:provider) { 'github' }
  let(:uid) { '111' }
  let(:stored_uid) { provider == 'mastodon' ? '111@mastodon.social' : uid }
  let(:auth) do
    OmniAuth::AuthHash.new(provider:, uid:, info: { urls: { 'Profile' => 'https://mastodon.social/@alice' } })
  end

  before do
    request.env['devise.mapping'] = Devise.mappings[:member]
    request.env['omniauth.auth'] = auth
    request.env['omniauth.params'] = { 'purpose' => 'delete_account' }
    sign_in member
  end

  %w(bluesky mastodon github).each do |name|
    context "with #{name}" do
      let(:provider) { name }

      before { create(:authentication, member:, provider:, uid: stored_uid) }

      it 'records a fresh confirmation for this member' do
        get provider
        token = session[AccountDeletionConfirmation::SESSION_KEY]
        expect(AccountDeletionConfirmation.fresh_for(member, token)).to exist
      end

      it 'returns to the Delete tab' do
        get provider
        expect(response).to redirect_to edit_member_registration_path(anchor: 'delete')
      end

      it 'does not delete the member during confirmation' do
        get provider
        expect(member.reload).not_to be_discarded
      end

      it 'does not change the connected accounts' do
        expect { get provider }.not_to change(Authentication, :count)
      end

      context 'with a different account' do
        let(:stored_uid) { 'someone-else' }

        it 'does not confirm deletion' do
          get provider
          expect(session[AccountDeletionConfirmation::SESSION_KEY]).to be_nil
        end

        it 'does not connect the account' do
          expect { get provider }.not_to change(Authentication, :count)
        end

        it 'explains the failure' do
          get provider
          expect(flash[:alert]).to eq I18n.t('devise_views.delete_confirmation_failed')
        end
      end
    end
  end

  context 'without a signed-in member' do
    before { sign_out member }

    it 'does not create a member' do
      expect { get :github }.not_to change(Member, :count)
    end

    it 'does not sign anyone in' do
      get :github
      expect(controller.current_member).to be_nil
    end

    it 'does not confirm deletion' do
      get :github
      expect(session[AccountDeletionConfirmation::SESSION_KEY]).to be_nil
    end
  end

  context 'with an account connected to another member' do
    before { create(:authentication, provider:, uid:, member: create(:member)) }

    it 'does not switch members' do
      get :github
      expect(controller.current_member).to eq member
    end

    it 'does not confirm deletion' do
      get :github
      expect(session[AccountDeletionConfirmation::SESSION_KEY]).to be_nil
    end
  end

  context 'with a different provider for the same uid' do
    before { create(:authentication, member:, provider: 'bluesky', uid:) }

    it 'does not confirm deletion' do
      get :github
      expect(session[AccountDeletionConfirmation::SESSION_KEY]).to be_nil
    end
  end

  context 'with the same Mastodon uid on another server' do
    let(:provider) { 'mastodon' }

    before { create(:authentication, member:, provider:, uid: '111@another.social') }

    it 'does not confirm deletion' do
      get :mastodon
      expect(session[AccountDeletionConfirmation::SESSION_KEY]).to be_nil
    end
  end

  context 'with missing authorization' do
    let(:auth) { nil }

    it 'does not confirm deletion' do
      get :github
      expect(session[AccountDeletionConfirmation::SESSION_KEY]).to be_nil
    end
  end

  context 'with an invalid Mastodon profile' do
    let(:provider) { 'mastodon' }
    let(:auth) { OmniAuth::AuthHash.new(provider:, uid:, info: {}) }

    it 'explains the failure' do
      get :mastodon
      expect(flash[:alert]).to eq I18n.t('devise_views.delete_confirmation_failed')
    end
  end
end
