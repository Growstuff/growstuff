# frozen_string_literal: true

require 'rails_helper'

describe HomeController, '#index' do
  let(:member) { create(:member) }
  let(:variety) { 'Brandywine' }
  let(:crop) { create(:crop, median_days_to_first_harvest: 20) }
  let(:planting) { create(:planting, owner: member, crop:, planted_at: 25.days.ago.to_date, variety:) }
  let(:page) { Capybara.string(response.body) }
  let(:card_selector) { ".home-crops .home-planting[href='#{planting_path(planting)}']" }

  before do
    planting
    sign_in member
    get root_path
  end

  it 'shows the variety beneath the crop name on the first-year card of a planting that is ready' do
    expect(page).to have_css("#{card_selector} .home-crop-name + .home-planting-variety", text: variety)
  end

  context 'without a variety' do
    let(:variety) { nil }

    it 'still shows the planting card' do
      expect(page).to have_css("#{card_selector} .home-crop-name", text: planting.crop_name)
    end

    it 'omits the variety line' do
      expect(page).to have_no_css("#{card_selector} .home-planting-variety")
    end
  end
end
