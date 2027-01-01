# frozen_string_literal: true

require 'rails_helper'

# Plantings and harvests are dated, not timed, so "today" must not turn into
# "19 hours ago" for someone whose midnight was hours back.
describe HomeHelper do
  include ActiveSupport::Testing::TimeHelpers

  describe '#ago_in_words' do
    around { |example| travel_to(Time.zone.local(2026, 10, 12, 19, 30)) { example.run } }

    it 'says today for a date that is today' do
      expect(helper.ago_in_words(Date.current)).to eq 'today'
    end

    it 'says yesterday' do
      expect(helper.ago_in_words(Date.current - 1)).to eq 'yesterday'
    end

    it 'counts days for an older date' do
      expect(helper.ago_in_words(Date.current - 5)).to eq '5 days ago'
    end

    it 'still counts hours for a time' do
      expect(helper.ago_in_words(3.hours.ago)).to eq 'about 3 hours ago'
    end
  end

  describe '#activity_summary' do
    it 'lists the kinds in the same order whichever came first' do
      expect(helper.activity_summary('update' => 2, 'harvest' => 1, 'planting' => 3)).to eq '3 plantings, 1 harvest and 2 updates'
    end
  end

  describe '#planting_picker_props' do
    subject(:props) { helper.planting_picker_props(dashboard) }

    let(:tomato) { create(:crop, name: 'tomato') }
    let(:heirloom) { create(:crop, name: 'heirloom tomato', parent: tomato) }
    let(:planting) { create(:planting, crop: heirloom) }
    let(:dashboard) { instance_double(MemberDashboard, harvest_choices: [planting], ready: []) }

    it 'says which crops the planting is a kind of, nearest first' do
      expect(props.first[:crop][:ancestor_ids]).to eq [heirloom.id, tomato.id]
    end

    it 'gives the address of the placeholder for a planting without a photo' do
      expect(props.first[:thumbnail]).to eq helper.image_path('placeholder_600.png')
    end
  end

  describe '#growing_table_props' do
    subject(:rows) { helper.growing_table_props(dashboard)[:rows] }

    let(:planting) { create(:planting, variety:) }
    let(:variety) { 'Brandywine' }
    let(:dashboard) { instance_double(MemberDashboard, growing: [planting], ready: [], gardens: [planting.garden]) }

    it 'includes the planting variety' do
      expect(rows.first[:variety]).to eq variety
    end

    context 'without a variety' do
      let(:variety) { nil }

      it 'leaves the variety empty' do
        expect(rows.first[:variety]).to be_nil
      end
    end
  end
end
