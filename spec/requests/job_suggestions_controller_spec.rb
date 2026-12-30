# frozen_string_literal: true

require 'rails_helper'

describe JobSuggestionsController do
  let(:member) { create(:member) }
  let(:carrot) { create(:crop, name: 'carrot') }
  let(:suggestions) { response.parsed_body }

  before { sign_in member }

  context 'with a crop that has the member\'s planting and seeds' do
    let!(:planting) { create(:planting, owner: member, crop: carrot) }
    let!(:seed) { create(:seed, owner: member, crop: carrot) }

    before { get job_suggestions_path, params: { q: 'carr' } }

    it 'offers the planting, then the seeds, then the crop' do
      expect(suggestions.pluck('jobbable_type')).to eq %w(Planting Seed Crop)
    end

    it 'says which planting' do
      expect(suggestions.first['jobbable_id']).to eq planting.id
    end

    it 'gives each suggestion the crop\'s icon' do
      expect(suggestions.pluck('icon_url').uniq).to eq [crop_path(carrot, format: 'svg')]
    end

    it 'says which seeds' do
      expect(suggestions.second['jobbable_id']).to eq seed.id
    end
  end

  context 'with plantings and seeds that are someone else\'s' do
    before do
      create(:planting, crop: carrot)
      create(:seed, crop: carrot)
      get job_suggestions_path, params: { q: 'carr' }
    end

    it 'offers only the crop' do
      expect(suggestions.pluck('jobbable_type')).to eq ['Crop']
    end
  end

  context 'without a match' do
    before { get job_suggestions_path, params: { q: 'zzzz' } }

    it 'offers nothing' do
      expect(suggestions).to eq []
    end
  end

  context 'without signing in' do
    before do
      sign_out member
      get job_suggestions_path, params: { q: 'carr' }
    end

    it 'redirects to sign in' do
      expect(response).to redirect_to(new_member_session_path)
    end
  end

  context 'when in a garden\'s to-do list' do
    let(:garden) { create(:garden, owner: member) }
    let(:other_garden) { create(:garden, owner: member) }
    let!(:here) { create(:planting, owner: member, crop: carrot, garden:) }
    let!(:there) { create(:planting, owner: member, crop: carrot, garden: other_garden) }

    before do
      create(:seed, owner: member, crop: carrot)
      get job_suggestions_path, params: { q: 'carr', garden_id: garden.id }
    end

    it 'offers only plantings' do
      expect(suggestions.pluck('jobbable_type')).to eq ['Planting']
    end

    it 'offers only the ones in that garden' do
      expect(suggestions.pluck('jobbable_id')).to eq [here.id]
    end

    it 'does not say which garden, as they are all in it' do
      expect(suggestions.first['label']).to eq 'carrot'
    end
  end

  context 'when in a garden with no such plant' do
    let(:garden) { create(:garden, owner: member) }

    before do
      create(:planting, owner: member, crop: carrot)
      get job_suggestions_path, params: { q: 'carr', garden_id: garden.id }
    end

    it 'offers nothing' do
      expect(suggestions).to eq []
    end
  end

  context 'when in a collaborated garden\'s to-do list' do
    let(:garden) { create(:garden) }
    let!(:planting) { create(:planting, owner: garden.owner, crop: carrot, garden:) }

    before do
      create(:garden_collaborator, garden:, member:)
      get job_suggestions_path, params: { q: 'carr', garden_id: garden.id }
    end

    it 'offers plantings in the collaborated garden' do
      expect(suggestions.pluck('jobbable_id')).to eq [planting.id]
    end
  end

  context 'when outside a garden with plantings in a collaborated garden' do
    let(:garden) { create(:garden) }
    let!(:planting) { create(:planting, owner: garden.owner, crop: carrot, garden:) }

    before do
      create(:garden_collaborator, garden:, member:)
      get job_suggestions_path, params: { q: 'carr' }
    end

    it 'offers plantings in the collaborated garden' do
      expect(suggestions.pluck('jobbable_id')).to include(planting.id)
    end
  end

  context 'with a bed matching the query' do
    let!(:garden) { create(:garden, owner: member, name: '2 - raised bed') }

    before { get job_suggestions_path, params: { q: '2' } }

    it 'offers the bed' do
      expect(suggestions.pluck('jobbable_type')).to include('Garden')
    end

    it 'says which bed' do
      expect(suggestions.first['garden_id']).to eq garden.id
    end

    it 'labels the suggestion with the bed name' do
      expect(suggestions.first['label']).to eq '2 - raised bed'
    end
  end

  context 'with a bed matching by substring' do
    let!(:garden) { create(:garden, owner: member, name: 'left bed') }

    before { get job_suggestions_path, params: { q: 'left' } }

    it 'offers the bed' do
      expect(suggestions.pluck('jobbable_type')).to include('Garden')
    end
  end

  context 'with a planting in a matching bed' do
    let(:garden) { create(:garden, owner: member, name: 'left bed') }
    let!(:planting) { create(:planting, owner: member, crop: carrot, garden:) }

    before { get job_suggestions_path, params: { q: 'left' } }

    it 'offers the bed then the planting' do
      expect(suggestions.pluck('jobbable_type')).to eq %w(Garden Planting)
    end
  end

  context 'with a planting matching by alternate name' do
    let(:tomato) { create(:crop, name: 'tomato') }
    let(:roma) { create(:alternate_name, crop: tomato, name: 'Roma') }
    let!(:planting) { create(:planting, owner: member, crop: tomato, alternate_name: roma) }

    before { get job_suggestions_path, params: { q: 'roma' } }

    it 'offers the planting' do
      expect(suggestions.first['jobbable_id']).to eq planting.id
    end

    it 'uses the alternate name in the label' do
      expect(suggestions.first['label']).to include('Roma')
    end
  end

  context 'with more planting matches than suggestion slots' do
    let(:garden) { create(:garden, owner: member, name: 'left bed') }

    # More matches than the response limit are needed to catch unbounded database reads.
    before { create_list(:planting, 12, owner: member, garden:, crop: carrot) } # rubocop:disable FactoryBot/ExcessiveCreateList

    def loaded_plantings(params)
      count = 0
      subscriber = lambda do |*args|
        payload = args.last
        count += payload[:record_count] if payload[:class_name] == 'Planting'
      end
      ActiveSupport::Notifications.subscribed(subscriber, 'instantiation.active_record') do
        get job_suggestions_path, params: params
      end
      count
    end

    it 'loads only the slots left after the bed suggestion' do
      expect(loaded_plantings(q: 'left')).to eq 9
    end

    it 'limits crop matches within a garden' do
      expect(loaded_plantings(q: 'carr', garden_id: garden.id)).to eq 10
    end

    it 'does not load direct matches when crop matches fill the response' do
      expect(loaded_plantings(q: 'carr')).to eq 10
    end
  end

  context 'when direct matches include already offered crop plantings' do
    let(:garden) { create(:garden, owner: member) }
    let(:other_crop) { create(:crop, name: 'turnip') }
    let(:variety) { create(:alternate_name, crop: other_crop, name: 'carrot coloured') }

    before do
      create_list(:planting, 2, owner: member, garden:, crop: carrot)
      create_list(:planting, 10, owner: member, garden:, crop: other_crop, alternate_name: variety)
      get job_suggestions_path, params: { q: 'carr' }
    end

    it 'fills the remaining slots with distinct suggestions' do
      expect(suggestions.map { |suggestion| suggestion.values_at('jobbable_type', 'jobbable_id') }.uniq.size).to eq 10
    end
  end
end
