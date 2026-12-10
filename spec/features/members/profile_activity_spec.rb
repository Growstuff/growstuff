# frozen_string_literal: true

require 'rails_helper'

describe 'Activity on a member profile' do
  let(:member) { create(:member, login_name: 'shiny') }

  before { Rails.cache.clear }

  context 'when they have planted something' do
    before do
      create(:planting, owner: member, garden: member.gardens.first, planted_at: Time.zone.today)
      visit member_path(member)
    end

    it 'shows what they did' do
      expect(page).to have_css('#activity article', text: /shiny.*Planted/m)
    end

    it 'has no box to comment without signing in', :js do
      expect(page).to have_no_css('#activity .feed-comment-form')
    end
  end

  context 'when they have harvested a planting' do
    before do
      create(:harvest, owner: member, harvested_at: Time.zone.today)
      visit member_path(member)
    end

    it 'has no recent harvests section' do
      expect(page).to have_no_css('#recent-harvests')
    end

    it 'shows the harvest in their activity' do
      expect(page).to have_css('#activity article', text: /Harvested/)
    end
  end

  context 'when they have a planting still growing' do
    before do
      create(:planting, owner: member, garden: member.gardens.first, planted_at: 1.week.ago)
      visit member_path(member)
    end

    it 'has no progress report' do
      expect(page).to have_no_css('#planting-progress')
    end

    it 'has no section of plantings ready to harvest' do
      expect(page).to have_no_css('#harvests')
    end
  end
end
