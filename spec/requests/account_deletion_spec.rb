# frozen_string_literal: true

require 'rails_helper'

describe 'Deleting an account through a connected provider' do # rubocop:disable RSpec/DescribeClass
  let(:member) do
    create(:member, email: nil, email_optional: true, settings: { 'password_set' => false })
  end
  let(:provider) { 'bluesky' }
  let(:auth_hash) do
    OmniAuth::AuthHash.new(provider:, uid: '111',
                           info: { name: 'alice.bsky.social', urls: { 'Profile' => 'https://mastodon.social/@alice' } })
  end

  before do
    allow(Authentication).to receive(:enabled_sign_in_providers).and_return(%w(bluesky mastodon github))
    allow(OmniAuth::Strategies::GrowstuffGithub).to receive(:enabled?).and_return(true)
    OmniAuth.config.mock_auth[provider.to_sym] = auth_hash
    stored_uid = provider == 'mastodon' ? ['111', 'mastodon.social'].join('@') : '111'
    create(:authentication, member:, provider:, uid: stored_uid, name: 'alice.bsky.social')
    sign_in member
  end

  after { OmniAuth.config.mock_auth[provider.to_sym] = nil }

  def confirm_identity
    post "/members/auth/#{provider}", params: { purpose: 'delete_account', handle: 'alice.bsky.social', identifier: 'mastodon.social' }
    get "/members/auth/#{provider}/callback"
  end

  %w(bluesky mastodon github).each do |name|
    context "with #{name}" do
      let(:provider) { name }

      it 'offers a POST confirmation form with a deletion purpose' do
        get edit_member_registration_path
        form = response.parsed_body.at_css("#delete form[action='/members/auth/#{provider}'][method='post']")
        expect(form.at_css('input[name="purpose"][value="delete_account"]')).to be_present
      end

      it 'keeps the final deletion as a separate step' do
        confirm_identity
        expect(member.reload).not_to be_discarded
      end

      it 'deletes after confirmation without a password' do
        confirm_identity
        delete member_registration_path
        expect(member.reload).to be_discarded
      end
    end
  end

  it 'prefills the Bluesky handle' do
    get edit_member_registration_path
    expect(response.parsed_body.at_css('#delete input[name="handle"]')['value']).to eq 'alice.bsky.social'
  end

  it 'does not show an unusable password field' do
    get edit_member_registration_path
    expect(response.parsed_body.at_css('#delete input[name="member[current_password]"]')).to be_nil
  end

  it 'does not offer unconnected providers' do
    get edit_member_registration_path
    expect(response.parsed_body.at_css('#delete form[action="/members/auth/github"]')).to be_nil
  end

  it 'does not nest the confirmation form inside the deletion form' do
    get edit_member_registration_path
    expect(response.parsed_body.css('#delete > form').size).to eq 2
  end

  it 'rejects an expired confirmation' do
    confirm_identity
    Timecop.travel(11.minutes.from_now) { delete member_registration_path }
    expect(member.reload).not_to be_discarded
  end

  it 'clears an earlier confirmation after a declined sign-in' do
    confirm_identity
    OmniAuth.config.mock_auth[provider.to_sym] = :access_denied
    confirm_identity
    expect(AccountDeletionConfirmation.where(member:)).not_to exist
  end

  it 'rejects a callback purpose that did not come from the request phase' do
    post "/members/auth/#{provider}"
    get "/members/auth/#{provider}/callback", params: { purpose: 'delete_account' }
    delete member_registration_path
    expect(member.reload).not_to be_discarded
  end

  context 'with Mastodon' do
    let(:provider) { 'mastodon' }

    it 'prefills the server' do
      get edit_member_registration_path
      expect(response.parsed_body.at_css('#delete input[name="identifier"]')['value']).to eq 'mastodon.social'
    end
  end

  context 'with a usable password' do
    let(:member) { create(:member) }

    it 'still offers the password field' do
      get edit_member_registration_path
      expect(response.parsed_body.at_css('#delete input[name="member[current_password]"]')).to be_present
    end
  end

  context 'when authorization is declined' do
    let(:auth_hash) { :access_denied }

    it 'explains that confirmation failed' do
      confirm_identity
      expect(flash[:alert]).to eq I18n.t('devise_views.delete_confirmation_failed')
    end

    it 'does not delete the account' do
      confirm_identity
      delete member_registration_path
      expect(member.reload).not_to be_discarded
    end
  end

  context 'with CSRF protection enabled' do
    around do |example|
      previous = ActionController::Base.allow_forgery_protection
      ActionController::Base.allow_forgery_protection = true
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = previous
    end

    it 'rejects a confirmation request without a CSRF token' do
      post "/members/auth/#{provider}", params: { purpose: 'delete_account' }
      expect(response).to redirect_to root_path
    end
  end
end
