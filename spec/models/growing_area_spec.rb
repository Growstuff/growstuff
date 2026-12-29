# frozen_string_literal: true

require 'rails_helper'

describe GrowingArea do
  subject(:area) { described_class.new(member).as_json }

  let(:member) { build(:member, location:, latitude: -41.3164, longitude: 174.8165) }
  let(:location) { '12 Example Street, Miramar, Wellington 6022, Wellington, New Zealand' }

  it('has the region and country, and no closer') { expect(area[:place]).to eq 'Wellington, New Zealand' }
  it('has the latitude to a whole degree') { expect(area[:latitude]).to eq(-41) }
  it('has the seasons of their hemisphere') { expect(area[:seasons][:spring]).to eq [9, 10, 11] }

  context 'when all they gave has numbers in it' do
    let(:location) { '12 Example Street' }

    it('is nothing') { expect(area).to be_nil }
  end

  context 'when they have not said where they are' do
    let(:member) { build(:member, location: nil, latitude: nil, longitude: nil) }

    it('is nothing') { expect(area).to be_nil }
  end
end
