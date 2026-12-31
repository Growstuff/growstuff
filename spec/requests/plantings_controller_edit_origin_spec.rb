# frozen_string_literal: true

require 'rails_helper'

describe PlantingsController do
  let(:member) { create(:member) }
  let(:planting) { create(:planting, owner: member, planted_from: 'seed', parent_seed: seed) }
  let(:seed) { create(:seed, owner: member) }
  let(:other_seed) { create(:seed, owner: member) }

  before { sign_in member }

  describe 'GET /plantings/:slug/edit' do
    before { get edit_planting_path(planting) }

    it 'includes the origin fields' do
      expect(Capybara.string(response.body)).to have_css('[data-react-component="PlantingOriginFields"]')
    end

    it 'preselects the linked packet without JavaScript' do
      expect(Capybara.string(response.body)).to have_css("select[name='planting[parent_seed_id]'] option[value='#{seed.id}'][selected]")
    end
  end

  describe 'GET /plantings/:slug/edit.json' do
    let(:another_members_seed) { create(:seed) }

    before do
      another_members_seed
      get edit_planting_path(planting, format: :json)
    end

    it 'includes the current packet' do
      expect(response.parsed_body.dig('origin', 'initial_value', 'parent_seed_id')).to eq seed.id
    end

    it 'offers the member seed packets' do
      expect(response.parsed_body.dig('origin', 'seeds').pluck('id')).to include(seed.id)
    end

    it 'does not offer another member packets' do
      expect(response.parsed_body.dig('origin', 'seeds').pluck('id')).not_to include(another_members_seed.id)
    end

    context 'with existing seedling details' do
      let(:planting) do
        create(:planting, owner: member, planted_from: 'seedling',
                         seedling_attributes: { source: 'nursery', supplier: 'Local nursery', label_text: 'Keep warm' })
      end

      it 'includes the seedling details' do
        expect(response.parsed_body.dig('origin', 'initial_value', 'seedling_attributes')).to include(
          'source' => 'nursery', 'supplier' => 'Local nursery', 'label_text' => 'Keep warm'
        )
      end
    end
  end

  describe 'PATCH /plantings/:slug' do
    def update_origin(attributes, **)
      patch planting_path(planting), params: { planting: attributes }, **
    end

    it 'changes the linked seed packet' do
      update_origin({ planted_from: 'seed', parent_seed_id: other_seed.id })
      expect(planting.reload.parent_seed).to eq other_seed
    end

    it 'removes the linked packet' do
      update_origin({ planted_from: 'seed', parent_seed_id: '' })
      expect(planting.reload.parent_seed).to be_nil
    end

    it 'follows the linked packet variety' do
      variety = create(:crop, parent: planting.crop)
      other_seed.update!(crop: variety)
      update_origin({ planted_from: 'seed', parent_seed_id: other_seed.id })
      expect(planting.reload.crop).to eq variety
    end

    it 'clears the packet when changing to another starting method' do
      update_origin({ planted_from: 'cutting', parent_seed_id: seed.id })
      expect(planting.reload.parent_seed).to be_nil
    end

    it 'saves seedling details with the other edits' do
      update_origin({ planted_from: 'seedling', description: 'New details',
                      seedling_attributes: { source: 'nursery', supplier: 'Local nursery', label_text: 'Keep warm' } })
      expect(planting.reload.seedling).to have_attributes(source: 'nursery', supplier: 'Local nursery', label_text: 'Keep warm')
    end

    it 'updates existing seedling details' do
      planting.create_seedling!(source: 'shop', supplier: 'Old shop')
      update_origin({ planted_from: 'seedling', seedling_attributes: { source: 'nursery', supplier: 'Local nursery' } })
      expect(planting.reload.seedling.supplier).to eq 'Local nursery'
    end

    it 'rejects another member packet' do
      update_origin({ planted_from: 'seed', parent_seed_id: create(:seed).id }, as: :json)
      expect(response).to have_http_status(:not_found)
    end

    it 'leaves the origin unchanged when other fields are updated' do
      update_origin({ description: 'New details' })
      expect(planting.reload.parent_seed).to eq seed
    end

    it 'does not save other edits if seedling details are invalid' do
      update_origin({ planted_from: 'seedling', description: 'New details', seedling_attributes: { source: 'invalid' } }, as: :json)
      expect(planting.reload.description).not_to eq 'New details'
    end

    context 'when editing another member planting' do
      let(:planting) { create(:planting) }

      it 'refuses the update' do
        update_origin({ planted_from: 'seed', parent_seed_id: seed.id }, as: :json)
        expect(response).to have_http_status(:forbidden)
      end
    end
  end
end
