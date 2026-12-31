# frozen_string_literal: true

require 'rails_helper'

describe YearSummariesController do
  let(:member) { create(:member) }
  let!(:summary) do
    create(:year_summary, member:, notified_at: Time.current, gardener_type: 'observer',
                          stats: { 'big_numbers' => { 'plantings' => 3 }, 'months' => [] })
  end

  describe 'GET show' do
    it 'shows the year to anyone' do
      get member_year_summary_path(member, '2026')
      expect(response).to have_http_status(:ok)
    end

    it 'puts their name on the cards' do
      get member_year_summary_path(member, '2026')
      expect(Capybara.string(response.body)).to have_css('.wrapped-card-name', text: member.login_name)
    end

    it 'is not found for a year they have none for' do
      get member_year_summary_path(member, '2025')
      expect(response).to have_http_status(:not_found)
    end

    it 'stops waiting once its member has looked' do
      sign_in member
      get member_year_summary_path(member, '2026')
      expect(summary.reload).to be_dismissed
    end
  end

  describe 'POST dismiss' do
    before { sign_in member }

    it 'puts it aside' do
      post member_year_summary_dismissal_path(member, '2026')
      expect(summary.reload).to be_dismissed
    end

    it "is not found for someone else's" do
      post member_year_summary_dismissal_path(create(:member), '2026')
      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'the splash' do
    before { sign_in member }

    it 'shows on other pages until they look' do
      get member_path(member)
      expect(Capybara.string(response.body)).to have_link('See my year', href: member_year_summary_path(member, '2026'))
    end
  end
end
