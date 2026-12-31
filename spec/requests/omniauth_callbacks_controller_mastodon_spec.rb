# frozen_string_literal: true

require 'rails_helper'

# The whole way back from a Mastodon server, with only the server's answers stubbed.
describe OmniauthCallbacksController, '#mastodon' do
  let(:server) { 'mastodon.social' }
  let(:account) { { 'id' => '111', 'username' => 'alice', 'url' => profile } }
  let(:profile) { 'https://mastodon.social/@alice' }
  let(:member) { create(:member) }
  let(:access_token) do
    instance_double(OAuth2::AccessToken, client: instance_double(OAuth2::Client, site: "https://#{server}"),
                                         get: instance_double(OAuth2::Response, parsed: account),
                                         token: 'token', refresh_token: nil, expires?: false, expired?: false)
  end

  before do
    OmniAuth.config.test_mode = false
    allow(MastodonClientService).to receive(:new)
      .and_return(instance_double(MastodonClientService, credentials_for: %w(client-id client-secret)))
    allow_any_instance_of(OmniAuth::Strategies::GrowstuffMastodon) # rubocop:disable RSpec/AnyInstance
      .to receive(:build_access_token).and_return(access_token)
    create(:mastodon_authentication, member:, uid: ['111', 'mastodon.social'].join('@'))
  end

  after { OmniAuth.config.test_mode = true }

  def sign_in_with_mastodon
    post member_mastodon_omniauth_authorize_path, params: { identifier: server }
    state = Rack::Utils.parse_query(URI.parse(response.location).query)['state']
    get member_mastodon_omniauth_callback_path, params: { code: 'code', state: }
  end

  shared_examples 'a refused sign in' do
    it 'signs nobody in' do
      sign_in_with_mastodon
      expect(controller.current_member).to be_nil
    end

    it 'creates no member' do
      expect { sign_in_with_mastodon }.not_to change(Member, :count)
    end

    it 'says the sign in failed' do
      sign_in_with_mastodon
      expect(flash[:alert]).to eq I18n.t('messages.mastodon_failed')
    end
  end

  context 'when the account is on that server' do
    it 'signs the member in' do
      sign_in_with_mastodon
      expect(controller.current_member).to eq member
    end
  end

  context 'when the profile address is in capitals' do
    let(:profile) { 'https://Mastodon.Social/@alice' }

    it 'signs the member in' do
      sign_in_with_mastodon
      expect(controller.current_member).to eq member
    end
  end

  context 'when the account is on another server' do
    let(:server) { 'other.example' }

    it_behaves_like 'a refused sign in'
  end

  context 'when the server is a subdomain of the one in the profile address' do
    let(:server) { 'other.mastodon.social' }

    it_behaves_like 'a refused sign in'
  end

  context 'without a profile address' do
    let(:profile) { nil }

    it_behaves_like 'a refused sign in'
  end

  context 'with a profile address that cannot be read' do
    let(:profile) { 'https://mastodon social/@alice' }

    it_behaves_like 'a refused sign in'
  end

  context 'when the server does not describe an account' do
    let(:account) { [] }

    it_behaves_like 'a refused sign in'
  end

  context 'when someone signed in connects an account from another server' do
    let(:server) { 'other.example' }
    # Not linked to anyone yet, so nothing else would stop it being linked.
    let(:account) { super().merge('id' => '222') }

    before { sign_in create(:member) }

    it 'does not link it' do
      expect { sign_in_with_mastodon }.not_to change(Authentication, :count)
    end
  end
end
