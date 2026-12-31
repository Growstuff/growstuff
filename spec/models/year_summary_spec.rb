# frozen_string_literal: true

require 'rails_helper'

describe YearSummary do
  describe '.period_for' do
    it 'covers the calendar year for a calendar edition' do
      expect(described_class.period_for('calendar-2026')).to eq Date.new(2026, 1, 1)..Date.new(2026, 12, 31)
    end

    it 'covers July to June for a Matariki edition' do
      expect(described_class.period_for('matariki-2027')).to eq Date.new(2026, 7, 1)..Date.new(2027, 6, 30)
    end

    it 'is nil for an edition we do not know' do
      expect(described_class.period_for('solstice-2026')).to be_nil
    end
  end

  describe 'validation' do
    subject(:summary) do
      described_class.new(member: create(:member), edition: 'calendar-2026', generated_at: Time.current,
                          period_start: Date.new(2026, 1, 1), period_end: Date.new(2025, 12, 31))
    end

    it 'needs the period to end after it starts' do
      expect(summary).not_to be_valid
    end
  end
end
