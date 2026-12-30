# frozen_string_literal: true

require 'rails_helper'

describe HomeController do
  let(:policy) { response.headers['Content-Security-Policy'] }
  let(:nonce) { policy[/'nonce-([^']+)'/, 1] }

  before { get root_path }

  it 'does not let inline scripts run' do
    expect(policy[/script-src [^;]+/]).not_to include('unsafe-inline')
  end

  it 'gives every script on the page the nonce' do
    expect(response.parsed_body.css('script[src]').pluck('nonce').uniq).to eq [nonce]
  end

  it 'gives the nonce to the script that closes the window an account was connected in' do
    sign_in create(:member)
    get connected_authentications_path
    expect(response.parsed_body.at_css('script')['nonce']).to eq nonce
  end

  it 'has a new nonce for each request' do
    first = nonce
    get root_path
    expect(response.headers['Content-Security-Policy']).not_to include(first)
  end
end
