# frozen_string_literal: true

require 'rails_helper'

describe DomesticatedAnimals::PromptDismissalsController do
  let(:member) { create(:member) }

  context 'when the feature is enabled' do
    before do
      Feature.find(:domesticated_animals).enabled = true
      sign_in member
    end

    it 'offers to add animals on the member\'s animals page' do
      get member_domesticated_animals_path(member)
      expect(Capybara.string(response.body)).to have_css("#animals-prompt a[href='#{new_domesticated_animal_path}']")
    end

    it 'hides the prompt when the member has an animal' do
      create(:domesticated_animal, owner: member)
      get member_domesticated_animals_path(member)
      expect(Capybara.string(response.body)).to have_no_css('#animals-prompt')
    end

    it 'does not prompt on another member\'s animals page' do
      get member_domesticated_animals_path(create(:member))
      expect(Capybara.string(response.body)).to have_no_css('#animals-prompt')
    end

    it 'does not prompt visitors' do
      sign_out member
      get member_domesticated_animals_path(member)
      expect(Capybara.string(response.body)).to have_no_css('#animals-prompt')
    end

    it 'remembers dismissal across visits' do
      post animal_prompt_dismissal_path
      get member_domesticated_animals_path(member)
      expect(Capybara.string(response.body)).to have_no_css('#animals-prompt')
    end

    it 'preserves other member settings when dismissing' do
      member.update!(settings: member.settings.merge('nursery_declined' => true))
      post animal_prompt_dismissal_path
      expect(member.reload).to be_nursery_declined
    end

    it 'returns to the member\'s animals after dismissal' do
      post animal_prompt_dismissal_path
      expect(response).to redirect_to(member_domesticated_animals_path(member))
    end

    it 'requires authentication to dismiss' do
      sign_out member
      post animal_prompt_dismissal_path
      expect(response).to redirect_to(new_member_session_path)
    end

    it 'still allows adding an animal after dismissal' do
      post animal_prompt_dismissal_path
      get new_domesticated_animal_path
      expect(response).to have_http_status(:ok)
    end
  end

  context 'when the feature is disabled' do
    before { sign_in member }

    it 'does not show the prompt' do
      get member_domesticated_animals_path(member)
      expect(Capybara.string(response.body)).to have_no_css('#animals-prompt')
    end

    it 'does not allow dismissal' do
      post animal_prompt_dismissal_path
      expect(response).to have_http_status(:not_found)
    end
  end
end
