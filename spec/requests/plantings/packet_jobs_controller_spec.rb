# frozen_string_literal: true

require 'rails_helper'

# The jobs on a seed's packet are offered to the grower when they sow it.
describe Plantings::PacketJobsController do
  include Devise::Test::IntegrationHelpers

  let(:jobs) { [{ 'type' => 'thin', 'name' => 'Thin the seedlings', 'words' => 'Thin <b>out</b>.' }, { 'name' => 'Remove dead flowers' }] }
  let(:seed) { create(:seed, suggestions: { 'facts' => {}, 'jobs' => jobs }) }
  let(:garden) { create(:garden, owner: seed.owner) }
  let(:planting) do
    create(:planting, owner: seed.owner, garden:, crop: seed.crop, parent_seed: seed, planted_from: 'seed', planted_at: Time.zone.today)
  end
  let(:page) { Capybara.string(response.body) }

  describe 'the planting page' do
    context 'with the grower' do
      before do
        sign_in seed.owner
        get planting_path(planting)
      end

      it('offers each job, ticked') { expect(page).to have_css('#packet-jobs input[name="add[]"][checked]', count: 2) }
      it('shows the packet\'s words as text') { expect(page).to have_no_css('#packet-jobs b') }
    end

    context 'with someone else' do
      before do
        sign_in create(:member)
        get planting_path(planting)
      end

      it('says nothing of them') { expect(page).to have_no_css('#packet-jobs') }
    end

    context 'when signed out' do
      before { get planting_path(planting) }

      it('says nothing of them') { expect(page).to have_no_css('#packet-jobs') }
    end
  end

  describe 'adding them' do
    before do
      sign_in seed.owner
      post planting_packet_jobs_path(planting), params: { add: ['Thin the seedlings'] }
    end

    it('makes a job of each one ticked') { expect(planting.jobs.pluck(:name)).to eq ['Thin the seedlings'] }

    it 'does not ask again' do
      get planting_path(planting)
      expect(page).to have_no_css('#packet-jobs')
    end
  end

  describe 'saying no' do
    before do
      sign_in seed.owner
      delete planting_packet_jobs_path(planting)
    end

    it('makes no jobs') { expect(planting.jobs).to be_empty }

    it 'does not ask again' do
      get planting_path(planting)
      expect(page).to have_no_css('#packet-jobs')
    end
  end

  describe 'someone else answering' do
    before do
      sign_in create(:member)
      post planting_packet_jobs_path(planting), params: { add: ['Thin the seedlings'] }
    end

    it('is not found') { expect(response).to have_http_status(:not_found) }
    it('makes no jobs') { expect(planting.jobs).to be_empty }
  end

  describe 'sowing the seed from the sowing dialog' do
    def sow(from)
      sign_in from.owner
      garden = create(:garden, owner: from.owner)
      planting = { garden_id: garden.id, crop_id: from.crop_id, quantity: 6, planted_from: 'seed', parent_seed_id: from.id,
                   planted_at: Time.zone.today }
      post plantings_path(format: :json), params: { planting: }
    end

    it 'says where the jobs are' do
      sow(seed)
      expect(response.parsed_body['packet_jobs']['url']).to eq planting_path(Planting.last, anchor: 'packet-jobs')
    end

    it 'says nothing for a packet without any' do
      sow(create(:seed))
      expect(response.parsed_body).not_to have_key('packet_jobs')
    end
  end
end
