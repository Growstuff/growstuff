# frozen_string_literal: true

require 'rails_helper'

describe AccountDeletionConfirmation do
  let(:member) { create(:member) }
  let(:token) { described_class.issue_for(member) }

  describe '.consume?' do
    it 'accepts a fresh token' do
      expect(described_class.consume?(member, token)).to be true
    end

    it 'rejects a reused token' do
      described_class.consume?(member, token)
      expect(described_class.consume?(member, token)).to be false
    end

    it 'rejects a token for another member' do
      expect(described_class.consume?(create(:member), token)).to be false
    end

    it 'rejects a missing token' do
      expect(described_class.consume?(member, nil)).to be false
    end

    it 'rejects an expired token' do
      token
      Timecop.travel(10.minutes.from_now) do
        expect(described_class.consume?(member, token)).to be false
      end
    end
  end
end
