# frozen_string_literal: true

require 'rails_helper'

# The owner's answer to what was read on their seed's packet.
describe Seeds::SuggestionsController do
  include Devise::Test::IntegrationHelpers

  let(:facts) { { 'brand' => 'D.T. Brown', 'row_spacing' => 30 } }
  let(:seed) { create(:seed, brand: nil, row_spacing: nil, suggestions: { 'facts' => facts }) }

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
    it('has nothing more to ask') { expect(SeedSuggestions.new(seed.reload)).not_to be_any }
  end

  context 'when someone else tries' do
    before do
      sign_in create(:member)
      patch seed_suggestions_path(seed), params: { accept: ['brand'] }
    end

    it('changes nothing') { expect(seed.reload.brand).to be_nil }
  end
end
