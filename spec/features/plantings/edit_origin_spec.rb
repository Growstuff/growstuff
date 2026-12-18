# frozen_string_literal: true

require 'rails_helper'

describe 'Editing a planting origin', :js do
  include_context 'signed in member'

  let(:garden) { create(:garden, owner: member) }
  let(:planting) { create(:planting, owner: member, garden: garden, planted_from: 'seed') }
  let(:seed) { create(:seed, owner: member, crop: planting.crop, batch_number: 'EDIT-PACKET') }

  before do
    seed
    visit edit_planting_path(planting)
    find_by_id('planting-origin-kind')
  end

  it 'saves a seed packet from the edit page' do
    find("#planting-origin-packet option[value='#{seed.id}']").select_option
    click_button I18n.t('plantings.form.save')
    expect(page).to have_css(".origin-answered a[href='#{seed_path(seed)}']")
  end

  it 'saves seedling details from the edit page' do
    select I18n.t('plantings.origin.kinds.seedling'), from: 'planting-origin-kind'
    select I18n.t('plantings.origin.seedling_sources.nursery'), from: 'planting-origin-source'
    fill_in 'planting-origin-supplier', with: 'Local nursery'
    click_button I18n.t('plantings.form.save')
    expect(page).to have_css('.origin-answered', text: 'Local nursery')
  end
end
