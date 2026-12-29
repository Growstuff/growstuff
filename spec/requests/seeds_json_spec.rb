# frozen_string_literal: true

require 'rails_helper'

# GET /plantings/:slug/seeds/new.json and POST /seeds.json are for our own React
# garden cards only: session cookie and CSRF token, same origin.
describe 'Saving seeds as JSON' do
  include Devise::Test::IntegrationHelpers

  let(:member) { create(:london_member) }
  let(:garden) { create(:garden, owner: member) }
  let(:crop) { create(:annual_crop, name: 'lettuce') }
  let!(:planting) { create(:planting, garden: garden, owner: member, crop: crop) }
  let(:json_headers) { { 'CONTENT_TYPE' => 'application/json', 'ACCEPT' => 'application/json' } }

  def save_seeds(**attributes)
    post '/seeds.json', params:  { seed: { parent_planting_id: planting.id, saved_at: '2026-09-21', quantity: 40,
                                           tradable_to: 'locally', description: 'Bolted early', **attributes } }.to_json,
                        headers: json_headers
  end

  describe 'loading the form' do
    before { sign_in member }

    it 'gives the crop, the trade choices and where the member is' do
      get "/plantings/#{planting.slug}/seeds/new.json", headers: { 'ACCEPT' => 'application/json' }

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to include(
        'crop' => { 'id' => crop.id, 'name' => 'lettuce' }, 'parent_planting_id' => planting.id,
        'tradable_to_values' => %w(nowhere locally nationally internationally),
        'location' => 'Greenwich, UK', 'settings_url' => '/members/edit'
      )
      expect(response.parsed_body['saved_at']).to eq Time.zone.today.to_s
    end

    it 'gives a form for a crop with no planting' do
      get "/seeds/new.json?crop_id=#{crop.id}", headers: { 'ACCEPT' => 'application/json' }

      expect(response.parsed_body).to include('crop' => { 'id' => crop.id, 'name' => 'lettuce' }, 'parent_planting_id' => nil)
    end

    it 'gives the planting variety for seeds saved from it' do
      planting.update!(variety: 'Little Gem')

      get "/plantings/#{planting.slug}/seeds/new.json", headers: { 'ACCEPT' => 'application/json' }

      expect(response.parsed_body['variety']).to eq('Little Gem')
    end

    it 'gives the current locale for the scanner' do
      get "/plantings/#{planting.slug}/seeds/new.json", headers: { 'ACCEPT' => 'application/json' }

      expect(response.parsed_body['locale']).to eq(I18n.locale.to_s)
    end

    it 'has no location when the member has not set one' do
      member.update_columns(location: nil)

      get "/plantings/#{planting.slug}/seeds/new.json", headers: { 'ACCEPT' => 'application/json' }

      expect(response.parsed_body['location']).to be_nil
    end
  end

  context 'when signed in' do
    before { sign_in member }

    describe 'looking up a barcode' do
      let(:barcode) { '9310428001017' }

      it 'combines the last three matching packets without copying plant before' do
        create(:seed, crop: crop, barcode: barcode, brand: 'Too old', batch_number: 'Old batch', plant_before: Date.new(2030, 12, 31))
        create(:seed, crop: crop, barcode: barcode, brand: 'Recent brand', variety: 'Roma')
        create(:seed, crop: crop, barcode: barcode, brand: nil, row_spacing: 25)
        create(:seed, crop: crop, barcode: barcode, brand: nil, variety: nil, how_to_sow: 'Direct sow')

        get '/seeds/barcode_match.json', params: {barcode: barcode, crop_id: crop.id}

        expect(response.parsed_body['seed']).to include('brand' => 'Recent brand', 'variety' => 'Roma', 'row_spacing' => 25, 'how_to_sow' => 'Direct sow')
        expect(response.parsed_body['seed']).not_to have_key('batch_number')
        expect(response.parsed_body['seed']).not_to have_key('plant_before')
      end

      it 'does not match another crop' do
        create(:seed, barcode: barcode, brand: 'Other')

        get '/seeds/barcode_match.json', params: {barcode: barcode, crop_id: crop.id}

        expect(response.parsed_body['seed']).to eq({})
      end

      it 'does not copy sow months from another member' do
        create(:seed, crop: crop, barcode: barcode, sow_months: [3, 4], brand: 'Other brand')

        get '/seeds/barcode_match.json', params: {barcode: barcode, crop_id: crop.id}

        expect(response.parsed_body['seed']).to include('brand' => 'Other brand')
        expect(response.parsed_body['seed']).not_to have_key('sow_months')
      end

      it 'copies sow months from the current member within the last three packets' do
        create(:seed, crop: crop, barcode: barcode, owner: member, sow_months: [5, 6])
        create(:seed, crop: crop, barcode: barcode, sow_months: [3, 4])

        get '/seeds/barcode_match.json', params: {barcode: barcode, crop_id: crop.id}

        expect(response.parsed_body['seed']['sow_months']).to eq([5, 6])
      end

      it 'identifies the crop when scanning before choosing one' do
        create(:seed, crop: crop, barcode: barcode, variety: 'Little Gem')

        get '/seeds/barcode_match.json', params: {barcode: barcode}

        expect(response.parsed_body['seed']).to include('crop' => { 'id' => crop.id, 'name' => crop.name }, 'variety' => 'Little Gem')
      end

      it 'returns the quantity of a matching packet' do
        create(:seed, crop: crop, barcode: barcode, quantity: 50)

        get '/seeds/barcode_match.json', params: {barcode: barcode}

        expect(response.parsed_body['seed']['quantity']).to eq(50)
      end

      { organic: 'certified organic', gmo: 'certified GMO-free', heirloom: 'heirloom', hardiness: 'hardy' }.each do |field, known|
        it "uses an older known #{field} when the newest packet says unknown" do
          create(:seed, crop: crop, barcode: barcode, field => known)
          create(:seed, crop: crop, barcode: barcode, field => 'unknown')

          get '/seeds/barcode_match.json', params: {barcode: barcode}

          expect(response.parsed_body['seed'][field.to_s]).to eq(known)
        end
      end
    end

    it 'saves the seeds from the planting and returns a link to them' do
      expect { save_seeds }.to change { planting.child_seeds.count }.by(1)

      expect(response).to have_http_status(:created)
      seed = planting.child_seeds.last
      expect(response.parsed_body['seed']).to eq('id' => seed.id, 'url' => "/seeds/#{seed.slug}")
      expect(seed).to have_attributes(owner: member, crop: crop, quantity: 40, tradable_to: 'locally',
                                      description: 'Bolted early', source: 'my own seed saving', saved_at: Date.new(2026, 9, 21))
    end

    it 'saves seeds of a crop with no planting' do
      expect do
        post '/seeds.json', params: { seed: { crop_id: crop.id, source: 'retail outlet' } }.to_json, headers: json_headers
      end.to change(member.seeds, :count).by(1)
    end

    it 'does not queue a flash message for the next page' do
      save_seeds

      get root_path
      expect(response.body).not_to include('to your stash')
    end

    it 'shows a linked success flash after a dialog requests one' do
      post '/seeds.json?show_seed_flash=1', params: {seed: {crop_id: crop.id, source: 'retail outlet'}}.to_json, headers: json_headers
      url = response.parsed_body.dig('seed', 'url')

      get root_path

      expect(response.body).to include("href=\"#{url}\"", 'See them, or complete more details')
    end

    it 'takes seeds with no quantity or notes' do
      expect { save_seeds(quantity: '', description: '', tradable_to: 'nowhere') }.to change(Seed, :count).by(1)

      expect(Seed.last).to have_attributes(quantity: nil, tradable_to: 'nowhere')
    end

    it 'returns the validation errors as 422 and saves nothing' do
      expect { save_seeds(tradable_to: 'the moon') }.not_to(change(Seed, :count))

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body['errors']).to have_key('tradable_to')
    end
  end

  it 'asks a visitor who is not signed in to sign in' do
    expect { save_seeds }.not_to(change(Seed, :count))

    expect(response).to have_http_status(:unauthorized)
  end
end
