# frozen_string_literal: true

require 'rails_helper'

describe 'The pages of a member whose account is deleted' do # rubocop:disable RSpec/DescribeClass
  let(:member) { create(:member) }

  %w(gardens gardens/inactive plantings harvests seeds posts jobs follows followers).each do |page|
    describe "/members/:slug/#{page}" do
      let(:path) { "/members/#{member.slug}/#{page}" }

      it 'is found before' do
        get path
        expect(response).to have_http_status :ok
      end

      it 'is not found after' do
        member.discard
        get path
        expect(response).to have_http_status :not_found
      end
    end
  end

  describe 'their stall', flipper: :garden_stall do
    before do
      create(:stall, :open, member:)
      member.discard
      get member_stall_path(member)
    end

    it 'is not found' do
      expect(response).to have_http_status :not_found
    end
  end
end
