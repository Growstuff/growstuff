# frozen_string_literal: true

require 'rails_helper'

# The owner's answer to what was read on their seed's packet.
describe Seeds::SuggestionsController do
  include Devise::Test::IntegrationHelpers

  let(:facts) { { 'brand' => 'D.T. Brown', 'row_spacing' => 30 } }
  let(:seed) { create(:seed, brand: nil, row_spacing: nil, suggestions: { 'facts' => facts }) }

  describe 'the list of them' do
    let(:page) { Capybara.string(response.body) }

    before { seed }

    context 'when there are some' do
      before do
        create(:seed, suggestions: { 'facts' => facts })
        %w(front back).each { |label| seed.photo_associations.create!(photo: create(:photo, owner: seed.owner), label:) }
        sign_in seed.owner
        get suggestions_seeds_path
      end

      it('has a form for each of their own seeds') { expect(page).to have_css('.seed-suggestions-seed', count: 1) }
      it('has both sides of the packet') { expect(page).to have_css('.seed-suggestions-packet img', count: 2) }
      it('comes back to the list') { expect(page).to have_css("form[action='#{seed_suggestions_path(seed, return: 'list')}']", count: 2) }
    end

    context 'when there are none' do
      before do
        sign_in create(:member)
        get suggestions_seeds_path
      end

      it('says so') { expect(page).to have_no_css('.seed-suggestions-seed') }
      it('is still a page') { expect(response).to have_http_status(:ok) }
    end

    context 'when not signed in' do
      before { get suggestions_seeds_path }

      it('asks them to') { expect(response).to redirect_to new_member_session_path }
    end
  end

  context 'when the owner answers in the list' do
    before do
      sign_in seed.owner
      patch seed_suggestions_path(seed, return: 'list'), params: { accept: ['brand'] }
    end

    it('goes back to the list') { expect(response).to redirect_to suggestions_seeds_path }
  end

  context 'when they open the notification' do
    before do
      SeedSuggestions.new(seed).notify
      sign_in seed.owner
      get notification_path(seed.owner.notifications.first)
    end

    it('goes to the list') { expect(response).to redirect_to suggestions_seeds_path }
  end

  context 'when the owner saves some' do
    before do
      sign_in seed.owner
      patch seed_suggestions_path(seed), params: { accept: ['brand'] }
    end

    it('goes back to the seed') { expect(response).to redirect_to seed_path(seed, anchor: 'facts') }
    it('saves those, and not the others') { expect(seed.reload).to have_attributes(brand: 'D.T. Brown', row_spacing: nil) }
  end

  context 'when the owner dismisses them' do
    before do
      sign_in seed.owner
      delete seed_suggestions_path(seed)
    end

    it('leaves the seed as it was') { expect(seed.reload.brand).to be_nil }
    it('is not waiting any more') { expect(SeedSuggestions.new(seed.reload)).not_to be_waiting }

    it('offers them back on the seed') do
      get seed_path(seed)
      expect(Capybara.string(response.body)).to have_css('.seed-suggestions-show')
    end
  end

  context 'when the owner changes their mind' do
    before do
      SeedSuggestions.new(seed).dismiss
      sign_in seed.owner
      post seed_suggestions_path(seed)
    end

    it('goes back to the seed') { expect(response).to redirect_to seed_path(seed, anchor: 'facts') }
    it('asks them again') { expect(SeedSuggestions.new(seed.reload)).to be_waiting }
  end

  context 'when someone else tries' do
    before do
      sign_in create(:member)
      patch seed_suggestions_path(seed), params: { accept: ['brand'] }
    end

    it('changes nothing') { expect(seed.reload.brand).to be_nil }
  end
end
