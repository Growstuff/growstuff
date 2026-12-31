# frozen_string_literal: true

require 'rails_helper'

describe 'Activity filters', driver: :rack_test do
  let(:member) { create(:member) }
  let(:crop) { create(:crop) }

  shared_examples 'an activity filter' do
    before { visit listing_path }

    it 'marks the active filter as the current page' do
      expect(page).to have_css("nav .nav-link.active[aria-current='page'][href='#{listing_path}']")
    end

    it 'does not nest a checkbox inside a link' do
      expect(page).to have_no_css('a input[type="checkbox"]')
    end

    it 'navigates to all records' do
      find_link(href: all_path).click
      expect(page).to have_css("nav .nav-link.active[aria-current='page'][href='#{all_path}']")
    end

    it 'navigates back to active records' do
      find_link(href: all_path).click
      find("nav .nav-link[href='#{listing_path}']").click
      expect(page).to have_current_path(listing_path)
    end
  end

  context 'with all plantings' do
    let(:listing_path) { plantings_path }
    let(:all_path) { plantings_path(all: 1) }

    it_behaves_like 'an activity filter'
  end

  context 'with a member’s plantings' do
    let(:listing_path) { member_plantings_path(member) }
    let(:all_path) { member_plantings_path(member, all: 1) }

    it_behaves_like 'an activity filter'
  end

  context 'with a crop’s plantings' do
    let(:listing_path) { crop_plantings_path(crop) }
    let(:all_path) { crop_plantings_path(crop, all: 1) }

    it_behaves_like 'an activity filter'
  end

  context 'with all jobs' do
    let(:listing_path) { jobs_path }
    let(:all_path) { jobs_path(all: 1) }

    it_behaves_like 'an activity filter'
  end

  context 'with a member’s jobs' do
    let(:listing_path) { member_jobs_path(member) }
    let(:all_path) { member_jobs_path(member, all: 1) }

    it_behaves_like 'an activity filter'
  end
end
