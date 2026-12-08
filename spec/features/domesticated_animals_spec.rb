# frozen_string_literal: true

require 'rails_helper'

describe 'Animal form' do
  include_context 'signed in member'

  before { Feature.find(:domesticated_animals).enable_member(member) }

  context 'when prompted to add animals' do
    before { visit member_domesticated_animals_path(member) }

    it 'opens the animal form in a dialog' do
      within('#animals-prompt') { click_link I18n.t('domesticated_animals.add') }
      expect(page).to have_css('[role="dialog"] #new_domesticated_animal')
    end

    it 'keeps the prompt dismissed after revisiting' do
      within('#animals-prompt') { click_button I18n.t('domesticated_animals.prompt.dismiss') }
      visit member_domesticated_animals_path(member)
      expect(page).to have_no_css('#animals-prompt')
    end
  end

  context 'when managing an animal\'s jobs' do
    let(:animal) { create(:domesticated_animal, owner: member) }

    before do
      create(:job, owner: member, jobbable: animal, name: 'Feed Clover', due_date: Time.zone.today)
      create(:job, owner: member, name: 'Unrelated job')
      visit domesticated_animal_path(animal)
    end

    it 'uses the garden notepad layout' do
      expect(page).to have_css('#jobs .garden-notepad .notepad .notepad-group-today', text: 'Feed Clover')
    end

    it 'crosses off a job in place' do
      click_button I18n.t('jobs.pad.cross_off', job: 'Feed Clover')
      expect(page).to have_css('#jobs .notepad-job.done', text: 'Feed Clover')
    end

    it 'keeps unrelated jobs out after changing a job' do
      click_button I18n.t('jobs.pad.cross_off', job: 'Feed Clover')
      find('#jobs .notepad-job.done', text: 'Feed Clover')
      expect(page).to have_no_css('#jobs .notepad-name', text: 'Unrelated job')
    end

    it 'links each quick-added job to the animal' do
      within('#jobs') do
        fill_in I18n.t('jobs.pad.add'), with: 'Check water'
        click_button I18n.t('jobs.pad.add_button')
        find('.notepad-name', text: 'Check water')
        fill_in I18n.t('jobs.pad.add'), with: 'Clean shelter'
        click_button I18n.t('jobs.pad.add_button')
        find('.notepad-name', text: 'Clean shelter')
      end
      expect(animal.jobs.where(name: ['Check water', 'Clean shelter']).count).to eq 2
    end
  end

  context 'when deleting an animal', :js do
    let!(:animal) { create(:domesticated_animal, owner: member) }

    before { visit domesticated_animal_path(animal) }

    it 'goes to their animals once confirmed' do
      accept_confirm { click_button I18n.t('domesticated_animals.delete') }
      expect(page).to have_current_path(member_domesticated_animals_path(member))
    end

    it 'keeps the animal when the confirmation is declined' do
      dismiss_confirm { click_button I18n.t('domesticated_animals.delete') }
      expect(DomesticatedAnimal.exists?(animal.id)).to be true
    end
  end

  context 'when adding an animal from the animals page' do
    before do
      visit member_domesticated_animals_path(member)
      within('.record-page .section-header') { click_link I18n.t('domesticated_animals.add') }
    end

    it 'opens the form in a dialog' do
      within('[role="dialog"]') do
        expect(page).to have_field('domesticated_animal_name')
      end
    end

    it 'prefills a species in the dialog' do
      within('[role="dialog"]') do
        choose I18n.t('domesticated_animals.categories.rabbit'), allow_label_click: true
        expect(page).to have_field('domesticated_animal_species', with: 'Oryctolagus cuniculus domesticus')
      end
    end

    it 'closes the dialog when cancelled' do
      within('[role="dialog"]') { click_link I18n.t('domesticated_animals.cancel') }
      expect(page).to have_no_css('[role="dialog"]')
    end

    it 'creates the animal from the dialog' do
      within('[role="dialog"]') do
        choose I18n.t('domesticated_animals.categories.rabbit'), allow_label_click: true
        fill_in 'domesticated_animal_name', with: 'Clover'
        choose I18n.t('domesticated_animals.alignments.chaotic_good'), allow_label_click: true
        click_button I18n.t('domesticated_animals.save')
      end
      expect(page).to have_css('.record-page h1', text: 'Clover')
    end

    it 'keeps invalid details in the dialog for correction' do
      within('[role="dialog"]') do
        choose I18n.t('domesticated_animals.categories.rabbit'), allow_label_click: true
        fill_in 'domesticated_animal_name', with: 'Clover'
        fill_in 'domesticated_animal_date_of_birth', with: '2020-02-01'
        find('.animal-advanced-options summary').click
        fill_in 'domesticated_animal_date_of_death', with: '2020-01-01'
        click_button I18n.t('domesticated_animals.save')
        expect(page).to have_css('.invalid-feedback')
      end
    end
  end

  context 'when adding an animal' do
    before { visit new_domesticated_animal_path }

    it 'asks for the category first' do
      within('#new_domesticated_animal') do
        expect(first('select, input:not([type="hidden"])', visible: :all)[:name]).to eq 'domesticated_animal[category]'
      end
    end

    it 'prefills the species from the selected category' do
      choose I18n.t('domesticated_animals.categories.chicken'), allow_label_click: true
      expect(page).to have_field('domesticated_animal_species', with: 'Gallus gallus domesticus')
    end

    it 'updates the suggested species when another category is chosen' do
      choose I18n.t('domesticated_animals.categories.chicken'), allow_label_click: true
      choose I18n.t('domesticated_animals.categories.cat'), allow_label_click: true
      expect(page).to have_field('domesticated_animal_species', with: 'Felis catus')
    end

    it 'allows another kind of animal without a suggested species' do
      choose I18n.t('domesticated_animals.categories.horse'), allow_label_click: true
      choose I18n.t('domesticated_animals.other_category_label'), allow_label_click: true
      expect(page).to have_field('domesticated_animal_species', with: '')
    end

    it 'offers a bio with a prompt' do
      expect(page).to have_field(I18n.t('domesticated_animals.fields.description'),
                                 placeholder: I18n.t('domesticated_animals.bio_placeholder'))
    end

    it 'leaves the alignment unrated initially' do
      expect(page).to have_checked_field('domesticated_animal_alignment_unrated', visible: :all)
    end

    it 'hides the date of death initially' do
      expect(page).to have_no_field('domesticated_animal_date_of_death')
    end

    it 'reveals the date of death when expanded' do
      find('.animal-advanced-options summary').click
      expect(page).to have_field('domesticated_animal_date_of_death')
    end
  end

  context 'when editing an animal with a date of death' do
    let(:animal) { create(:domesticated_animal, owner: member, date_of_death: Date.new(2020, 1, 1)) }

    it 'shows the saved date of death' do
      visit edit_domesticated_animal_path(animal)
      expect(page).to have_field('domesticated_animal_date_of_death', with: '2020-01-01')
    end

    it 'selects the saved category' do
      visit edit_domesticated_animal_path(animal)
      expect(page).to have_checked_field('domesticated_animal_category_chicken', visible: :all)
    end
  end

  context 'when editing an animal with an alignment' do
    let(:animal) { create(:domesticated_animal, owner: member, alignment: 'chaotic_neutral') }

    it 'selects the saved alignment' do
      visit edit_domesticated_animal_path(animal)
      expect(page).to have_checked_field('domesticated_animal_alignment_chaotic_neutral', visible: :all)
    end
  end
end

describe 'Animal weight' do
  include_context 'signed in member'

  let(:animal) { create(:domesticated_animal, owner: member) }

  before { Feature.find(:domesticated_animals).enable_member(member) }

  context 'when recording a weight' do
    before do
      visit domesticated_animal_path(animal)
      click_button I18n.t('domesticated_animals.weight.record')
      within('[role="dialog"]') do
        find('.pill-choice', text: 'Yesterday').click
        fill_in 'animal_weight[weight_quantity]', with: '3.2'
        click_button I18n.t('domesticated_animals.weight.save')
      end
    end

    it 'lists the weight' do
      expect(page).to have_css('#weight tbody tr', text: '3.2 kg')
    end

    it 'draws the chart' do
      expect(page).to have_css('#weight .animal-weight-chart')
    end
  end

  context 'with a recorded weight' do
    before do
      create(:animal_weight, domesticated_animal: animal)
      visit domesticated_animal_path(animal)
      accept_confirm { click_button I18n.t('domesticated_animals.weight.delete') }
    end

    it 'removes it' do
      expect(page).to have_no_css('#weight tbody tr')
    end
  end

  context 'when viewing another member\'s animal' do
    let(:animal) { create(:domesticated_animal) }

    before do
      Feature.find(:domesticated_animals).enable_member(animal.owner)
      create(:animal_weight, domesticated_animal: animal)
      visit domesticated_animal_path(animal)
    end

    it 'shows their weights' do
      expect(page).to have_css('#weight tbody tr')
    end

    it 'does not offer to record one' do
      expect(page).to have_no_button(I18n.t('domesticated_animals.weight.record'))
    end
  end
end

describe 'Animal eggs' do
  include_context 'signed in member'

  let(:animal) { create(:domesticated_animal, owner: member, category: 'chicken', lays_eggs: true) }

  before { Feature.find(:domesticated_animals).enable_member(member) }

  context 'when recording eggs' do
    before do
      visit domesticated_animal_path(animal)
      click_button I18n.t('domesticated_animals.eggs.record')
      within('[role="dialog"]') do
        find('.pill-choice', text: 'Yesterday').click
        fill_in 'animal_egg[quantity]', with: '2'
        click_button I18n.t('domesticated_animals.eggs.save')
      end
    end

    it 'lists the eggs' do
      expect(page).to have_css('#eggs tbody tr', text: '2')
    end
  end

  context 'when the animal does not lay eggs' do
    let(:animal) { create(:domesticated_animal, owner: member, category: 'cat') }

    before { visit domesticated_animal_path(animal) }

    it 'does not offer to record eggs' do
      expect(page).to have_no_button(I18n.t('domesticated_animals.eggs.record'))
    end

    it 'has no eggs section' do
      expect(page).to have_no_css('#eggs')
    end
  end

  context 'with recorded eggs' do
    before do
      create(:animal_egg, domesticated_animal: animal)
      visit domesticated_animal_path(animal)
      accept_confirm { click_button I18n.t('domesticated_animals.eggs.delete') }
    end

    it 'removes them' do
      expect(page).to have_no_css('#eggs tbody tr')
    end
  end
end
