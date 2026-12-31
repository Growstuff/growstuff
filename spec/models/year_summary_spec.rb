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

  describe '#subject' do
    it 'is the year for a calendar edition' do
      expect(build(:year_summary, edition: 'calendar-2026').subject).to eq '2026'
    end

    it 'names a Matariki edition' do
      expect(build(:year_summary, edition: 'matariki-2027').subject).to eq 'Matariki 2027'
    end
  end

  describe '.edition_from_param' do
    it 'takes a bare year as a calendar edition' do
      expect(described_class.edition_from_param('2026')).to eq 'calendar-2026'
    end

    it 'keeps any other edition as it is' do
      expect(described_class.edition_from_param('matariki-2027')).to eq 'matariki-2027'
    end
  end

  describe '.waiting_for' do
    let(:member) { create(:member) }
    let!(:summary) { create(:year_summary, member:, notified_at: Time.current) }

    it 'is the summary they were told about' do
      expect(described_class.waiting_for(member)).to eq summary
    end

    it 'is nil once they have dismissed it' do
      summary.dismiss!
      expect(described_class.waiting_for(member.reload)).to be_nil
    end

    it 'is nil before they are told' do
      summary.update!(notified_at: nil)
      expect(described_class.waiting_for(member)).to be_nil
    end
  end
end
