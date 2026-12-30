# frozen_string_literal: true

require 'rails_helper'

describe JobsController, '#create' do
  let(:member) { create(:member) }
  # The notepad adds a job with an AJAX request.
  let(:headers) { { 'X-Requested-With' => 'XMLHttpRequest' } }

  before { sign_in member }

  context 'with a name' do
    before { post jobs_path, params: { job: { name: 'Sow the peas' } }, headers: }

    it 'creates the job' do
      expect(member.jobs.pluck(:name)).to eq ['Sow the peas']
    end

    it 'responds with created' do
      expect(response).to have_http_status(:created)
    end

    it 'sends back the groups with the new job in them' do
      expect(response.body).to include('Sow the peas')
    end
  end

  context 'with an action and the crop to do it to' do
    let(:crop) { create(:crop) }

    let(:job) { { name: 'Plant tomato', action: 'plant', jobbable_type: 'Crop', jobbable_id: crop.id } }

    before { post jobs_path, params: { job: }, headers: }

    it 'remembers the action' do
      expect(member.jobs.find_by(name: 'Plant tomato')).to be_action_plant
    end
  end

  context 'with an action that does not go with the job' do
    before { post jobs_path, params: { job: { name: 'Plant tomato', action: 'plant' } }, headers: }

    it 'responds with unprocessable entity' do
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  context 'when adding from a garden\'s to-do list' do
    let(:garden) { create(:garden, owner: member) }
    let(:page) { Capybara.string(response.body) }

    before do
      create(:job, owner: member, name: 'Elsewhere')
      post jobs_path, params: { job: { name: 'Net the berries', garden_id: garden.id }, garden_id: garden.id }, headers:
    end

    it 'adds the job to the garden' do
      expect(member.jobs.find_by(name: 'Net the berries').garden).to eq garden
    end

    it 'sends back the garden\'s jobs' do
      expect(page).to have_css('.notepad-name', text: 'Net the berries')
    end

    it 'leaves out the jobs elsewhere' do
      expect(page).to have_no_css('.notepad-name', text: 'Elsewhere')
    end

    it 'leaves out the garden chip, as they are all for it' do
      expect(page).to have_no_css('.notepad-chip.garden')
    end
  end

  context 'when adding from an animal\'s notepad', flipper: :domesticated_animals do
    let(:animal) { create(:domesticated_animal, owner: member) }

    before do
      create(:job, owner: member, name: 'Elsewhere')
      post jobs_path, params: {
        job: { name: 'Feed the hens', jobbable_type: 'DomesticatedAnimal', jobbable_id: animal.id }, animal_id: animal.id
      }, headers:
    end

    it 'links the new job to the animal' do
      expect(member.jobs.find_by!(name: 'Feed the hens').jobbable).to eq animal
    end

    it 'returns the animal job in the shared notepad rows' do
      expect(Capybara.string(response.body)).to have_css('.notepad-name', text: 'Feed the hens')
    end

    it 'leaves unrelated jobs out of the response' do
      expect(Capybara.string(response.body)).to have_no_css('.notepad-name', text: 'Elsewhere')
    end
  end

  context 'with the link left empty, as the notepad sends it' do
    before { post jobs_path, params: { job: { name: 'Sow the peas', jobbable_type: '', jobbable_id: '' } }, headers: }

    it 'creates the job' do
      expect(member.jobs.pluck(:name)).to eq ['Sow the peas']
    end

    it 'links it to nothing' do
      expect(member.jobs.first.jobbable).to be_nil
    end
  end

  context 'with a planting of the member\'s to link to' do
    let(:planting) { create(:planting, owner: member) }

    before do
      post jobs_path, params: { job: { name: 'Stake the tomatoes', jobbable_type: 'Planting', jobbable_id: planting.id } }, headers:
    end

    it 'links the job to the planting' do
      expect(member.jobs.first.planting).to eq planting
    end
  end

  context 'with something else to link to' do
    before do
      post jobs_path, params: { job: { name: 'Water', jobbable_type: 'Member', jobbable_id: member.id } }, headers:
    end

    it 'rejects it' do
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  context 'with a planting variety mentioned in the job' do
    let(:crop) { create(:crop, name: 'tomato') }
    let(:variety) { create(:alternate_name, crop:, name: 'Roma') }
    let(:planting) { create(:planting, owner: member, crop:, alternate_name: variety) }
    let(:row) { Capybara.string(response.body).find('.notepad-job') }

    before do
      post jobs_path, params: { job: { name: 'Stake', mentions: [{ type: 'Planting', id: planting.id }] } }, headers:
    end

    it 'shows the variety on the saved chip' do
      expect(row).to have_css('.notepad-chip', text: planting.display_name)
    end

    it 'uses the variety in the inline editor' do
      expect(JSON.parse(row['data-mentions']).first['label']).to eq planting.display_name
    end
  end

  context 'without a name' do
    before { post jobs_path, params: { job: { name: '' } }, headers: }

    it 'rejects it' do
      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'creates nothing' do
      expect(member.jobs.count).to eq 0
    end
  end
end
