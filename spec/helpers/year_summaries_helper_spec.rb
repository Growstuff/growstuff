# frozen_string_literal: true

require 'rails_helper'

describe YearSummariesHelper do
  let(:metrics) do
    { 'plantings' => 10, 'harvests' => 4, 'new_crops' => 3, 'top_crop_plantings' => 4, 'planned_jobs' => 12,
      'planned_jobs_done' => 9, 'observations' => 11, 'observed_plantings' => 3, 'harvests_measured' => 4,
      'plantings_dated' => 10, 'plantings_photographed' => 5 }
  end
  let(:summary) { build(:year_summary, stats: { 'types' => { 'metrics' => metrics } }) }

  describe '#year_summary_evidence' do
    it 'words the evidence from their numbers' do
      expect(helper.year_summary_evidence(summary, 'organiser')).to eq '9 of the 12 jobs you planned, done'
    end

    it 'gives shares as percentages' do
      expect(helper.year_summary_evidence(summary, 'devotee')).to eq '40% of your plantings were one crop'
    end

    it 'averages the completeness of their records' do
      expect(helper.year_summary_evidence(summary, 'record_keeper')).to eq 'Your records were 83% complete'
    end

    context 'without metrics' do
      let(:metrics) { {} }

      it { expect(helper.year_summary_evidence(summary, 'observer')).to be_nil }
    end
  end

  describe '#year_summary_supporting' do
    it 'leaves out the numbers that are none' do
      expect(helper.year_summary_supporting('photos' => 2, 'seed_swaps' => 0, 'new_followers' => 1))
        .to eq '2 photos · 1 new follower'
    end
  end

  describe '#year_summary_months' do
    subject(:months) { helper.year_summary_months(stats) }

    let(:stats) do
      { 'months'        => [{ 'month' => '2026-01', 'plantings' => 4, 'harvests' => 0 },
                            { 'month' => '2026-02', 'plantings' => 1, 'harvests' => 2 }],
        'busiest_month' => { 'month' => '2026-02', 'harvests' => 2 } }
    end

    it 'sizes the bars against the busiest month' do
      expect(months.map { |month| [month[:plantings_height], month[:harvests_height]] }).to eq [[100, 0], [25, 50]]
    end

    it 'marks the busiest month' do
      expect(months.pluck(:busiest)).to eq [false, true]
    end
  end

  describe '#year_summary_posts' do
    subject(:posts) { helper.year_summary_posts([kept, deleted].map { |post| { 'post_id' => post.id } }).map(&:first) }

    let(:kept) { create(:post) }
    let(:deleted) { create(:post).tap(&:destroy) }

    it 'leaves out a post deleted since' do
      expect(posts).to eq [kept]
    end
  end

  describe '#year_summary_type_icon' do
    it 'has an icon for every gardener type' do
      types = GardenerTypes::TYPES.keys + [GardenerTypes::NEW_SHOOT, GardenerTypes::STEADY]
      expect(types - described_class::TYPE_ICONS.keys).to be_empty
    end
  end
end
