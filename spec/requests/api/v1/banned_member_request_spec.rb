# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Requests with the token of a banned member' do
  include_context 'with an API member'

  let(:garden) { create(:garden, owner: member, name: 'Back yard') }

  # The headers make the token, which the member had before they were banned.
  before do
    auth_headers
    garden
    member.ban!
  end

  it 'refuses additions' do
    params = { data: { type: 'gardens', attributes: { name: 'Front yard' } } }
    post '/api/v1/gardens', params: params.to_json, headers: auth_headers
    expect(response).to have_http_status(:unauthorized)
  end

  it 'refuses changes' do
    params = { data: { type: 'gardens', id: garden.id.to_s, attributes: { name: 'Front yard' } } }
    patch "/api/v1/gardens/#{garden.id}", params: params.to_json, headers: auth_headers
    expect(response).to have_http_status(:unauthorized)
  end

  it 'refuses deletion' do
    delete "/api/v1/gardens/#{garden.id}", headers: auth_headers
    expect(response).to have_http_status(:unauthorized)
  end

  it 'works again once the ban is lifted' do
    member.undiscard
    delete "/api/v1/gardens/#{garden.id}", headers: auth_headers
    expect(response).to have_http_status(:no_content)
  end
end
