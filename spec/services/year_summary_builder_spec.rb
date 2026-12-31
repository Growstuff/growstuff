# frozen_string_literal: true

require 'rails_helper'

describe YearSummaryBuilder do
  subject(:builder) { described_class.new('calendar-2025') }

  let(:signed_in) { Time.zone.local(2025, 2, 1) }
  let(:gardener) { create(:member, created_at: Time.zone.local(2020, 1, 1), current_sign_in_at: signed_in) }

  def plant(member, on)
    create(:planting, owner: member, garden: member.gardens.first, planted_at: on)
  end

  before { plant(gardener, Date.new(2025, 3, 1)) }

  describe '#active_members' do
    it 'has members who signed in since the period began and planted in it' do
      expect(builder.active_members).to eq [gardener]
    end

    it 'leaves out members who have not signed in since the period began' do
      gardener.update!(current_sign_in_at: Time.zone.local(2024, 12, 1))
      expect(builder.active_members).to be_empty
    end

    it 'leaves out members with no planting in the period' do
      plant(create(:member, current_sign_in_at: signed_in), Date.new(2024, 3, 1))
      expect(builder.active_members).to eq [gardener]
    end
  end

  describe '#build_all' do
    let(:summary) { gardener.year_summaries.find_by(edition: 'calendar-2025') }

    it 'saves a summary with the period' do
      builder.build_all
      expect(summary.period).to eq Date.new(2025, 1, 1)..Date.new(2025, 12, 31)
    end

    it 'stores the stats' do
      builder.build_all
      expect(summary.stats.dig('big_numbers', 'plantings')).to eq 1
    end

    it 'gives a gardener type' do
      builder.build_all
      expect(summary.gardener_type).to eq GardenerTypes::STEADY
    end

    it 'replaces a summary built before' do
      builder.build_all
      expect { builder.build_all }.not_to change(YearSummary, :count)
    end

    it 'removes the summaries of members no longer active' do
      builder.build_all
      gardener.plantings.destroy_all
      builder.build_all
      expect(summary).to be_nil
    end
  end

  describe '#notify_all' do
    before do
      create(:cropbot)
      builder.build_all
    end

    it 'tells each member their summary is ready' do
      expect { builder.notify_all }.to change { gardener.notifications.count }.by(1)
    end

    it 'tells them only once' do
      builder.notify_all
      expect { builder.notify_all }.not_to(change { gardener.notifications.count })
    end

    it 'takes it back if their summary is removed' do
      builder.notify_all
      gardener.plantings.destroy_all
      expect { builder.build_all }.to change { gardener.notifications.count }.by(-1)
    end
  end

  context 'with an edition we do not know' do
    it 'refuses it' do
      expect { described_class.new('solstice-2025') }.to raise_error(ArgumentError)
    end
  end
end
