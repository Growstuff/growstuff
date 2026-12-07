# frozen_string_literal: true

require 'rails_helper'

describe DayUpdate do
  let(:member) { create(:member) }
  let(:day) { Date.new(2026, 10, 12) }

  describe '.key' do
    it 'is the member and the day' do
      expect(described_class.key(member.id, day)).to eq "#{member.id}:2026-10-12"
    end
  end

  describe '.from_key' do
    let(:key) { described_class.key(member.id, day) }

    it 'makes the row the first time' do
      expect { described_class.from_key(key) }.to change(described_class, :count).by(1)
    end

    it 'finds it again after that' do
      first = described_class.from_key(key)
      expect(described_class.from_key(key)).to eq first
    end

    it 'is the member\'s day' do
      expect(described_class.from_key(key)).to have_attributes(owner: member, day:)
    end

    it 'finds the row another request made first' do
      first = described_class.from_key(key)
      allow(described_class).to receive(:find_by).and_return(nil)
      expect(described_class.from_key(key)).to eq first
    end

    it 'is not found for a day that makes no sense' do
      expect { described_class.from_key("#{member.id}:someday") }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it 'is not found for a member that does not exist' do
      expect { described_class.from_key("0:2026-10-12") }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it 'is not found for a day that has not come yet' do
      expect { described_class.from_key(described_class.key(member.id, Time.zone.today + 1)) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it 'makes no row when it is not found' do
      expect { described_class.from_key("#{member.id}:someday") rescue nil }.not_to change(described_class, :count) # rubocop:disable Style/RescueModifier
    end
  end

  describe '#worth_commenting_on?' do
    subject(:update) { described_class.from_key(described_class.key(member.id, day)) }

    context 'when they did something that day' do
      before { create(:planting, owner: member, planted_at: day) }

      it { is_expected.to be_worth_commenting_on }
    end

    context 'when they did nothing near that day' do
      before { create(:planting, owner: member, planted_at: day - 10) }

      it { is_expected.not_to be_worth_commenting_on }
    end

    context 'when it has comments, whatever became of what they did' do
      before { create(:comment, commentable: update) }

      it { is_expected.to be_worth_commenting_on }
    end
  end

  describe '#to_s' do
    it 'says whose day it is' do
      expect(described_class.from_key(described_class.key(member.id, day)).to_s).to include(member.login_name)
    end
  end
end
