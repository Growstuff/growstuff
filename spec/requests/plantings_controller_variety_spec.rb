# frozen_string_literal: true

require 'rails_helper'

describe PlantingsController do
  let(:member) { create(:member) }
  let(:garden) { create(:garden, owner: member) }
  let(:seed) { create(:seed, owner: member, variety: 'Brandywine') }
  let(:planting) { create(:planting, owner: member, garden:, variety: 'Roma') }

  before { sign_in member }

  describe 'POST /plantings' do
    it 'copies the seed variety' do
      post plantings_path, params: { planting: { garden_id: garden.id, parent_seed_id: seed.id } }
      expect(member.plantings.last.variety).to eq seed.variety
    end

    it 'saves a variety without a seed' do
      post plantings_path, params: { planting: { garden_id: garden.id, crop_id: seed.crop_id, variety: 'Roma' } }
      expect(member.plantings.last.variety).to eq 'Roma'
    end
  end

  describe 'GET /plantings/new' do
    before { get new_planting_path(seed_id: seed.to_param) }

    it 'prefills the seed variety' do
      expect(Capybara.string(response.body)).to have_css('input[name="planting[variety]"][value="Brandywine"]')
    end
  end

  describe 'GET /plantings/:slug/edit.json' do
    before { get edit_planting_path(planting, format: :json) }

    it 'includes the saved variety' do
      expect(response.parsed_body.dig('planting', 'variety')).to eq planting.variety
    end
  end

  describe 'PATCH /plantings/:slug' do
    it 'updates the variety' do
      patch planting_path(planting), params: { planting: { variety: 'Brandywine' } }
      expect(planting.reload.variety).to eq 'Brandywine'
    end

    it 'clears the variety' do
      patch planting_path(planting), params: { planting: { variety: '' } }
      expect(planting.reload.variety).to be_nil
    end
  end
end
