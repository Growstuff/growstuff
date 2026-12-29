# frozen_string_literal: true

require 'rails_helper'

# What is read on a seed's packet is suggested to its owner by a script, with an admin's token.
RSpec.describe 'Suggesting facts for a seed' do
  include_context 'with an API member'

  let(:seed) { create(:seed, brand: nil) }
  let(:comment) { 'The front says 5 to 8 days and the back says 7 to 10.' }
  let(:suggested) do
    { 'facts' => { 'brand' => 'D.T. Brown', 'sow_months' => [9, 10], 'organic' => 'very' }, 'comment' => comment, 'by' => 'a-model' }
  end

  def suggest
    patch "/api/v1/seeds/#{seed.id}", headers: auth_headers,
                                      params:  { data: { type: 'seeds', id: seed.id.to_s, attributes: { suggestions: suggested } } }.to_json
  end

  context 'with an admin' do
    let(:member) { create(:admin_member) }

    before { suggest }

    it('is saved') { expect(response).to have_http_status(:ok) }
    it('keeps the facts a seed can have') { expect(seed.reload.suggestions['facts']).to eq suggested['facts'].except('organic') }
    it('keeps the comment') { expect(seed.reload.suggestions['comment']).to eq comment }
    it('does not change the seed itself') { expect(seed.reload.brand).to be_nil }
    it('does not show them') { expect(json['data']['attributes']).not_to have_key('suggestions') }
    it('tells the owner') { expect(seed.owner.notifications.count).to eq 1 }
  end

  context 'with the owner of the seed' do
    let(:member) { seed.owner }

    before { suggest }

    it('is forbidden') { expect(response).to have_http_status(:forbidden) }
    it('is not saved') { expect(seed.reload.suggestions).to be_nil }
  end

  describe 'where its owner lives' do
    subject(:attributes) { json['data']['attributes'] }

    let(:owner) { create_located_member('Wellington, New Zealand', -41.3, 174.8) }
    let(:seed) { create(:seed, owner:) }

    before { get "/api/v1/seeds/#{seed.id}", headers: auth_headers }

    context 'with an admin' do
      let(:member) { create(:admin_member) }

      it('is there') { expect(attributes['owner-area']).to include('place' => 'Wellington, New Zealand') }
    end

    context 'with anyone else' do
      let(:member) { create(:member) }

      it('is not') { expect(attributes).not_to have_key('owner-area') }

      it 'is not there to be asked for' do
        get "/api/v1/seeds/#{seed.id}", params: { fields: { seeds: 'owner_area' } }, headers: auth_headers
        expect(response.body).not_to include('seasons')
      end
    end
  end

  describe 'finding the seeds to read' do
    let(:member) { create(:member) }
    let(:read) { create(:seed, suggestions: { 'facts' => {} }) }

    before do
      [seed, read].each { |packet| packet.photo_associations.create!(photo: create(:photo, owner: packet.owner), label: 'back') }
      create(:seed)
      get '/api/v1/seeds', params: { filter: { needs_suggestions: 'true' }, include: 'crop' }, headers: auth_headers
    end

    it('has those with a packet photo not read yet') { expect(json['data'].pluck('id')).to eq [seed.id.to_s] }
  end
end
