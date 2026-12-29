# frozen_string_literal: true

require 'rails_helper'

describe PacketJob do
  describe '.clean' do
    subject(:clean) { described_class.clean(given) }

    let(:job) { { 'type' => 'thin', 'name' => 'Thin the seedlings', 'words' => 'Thin to 15cm.', 'days_after_sowing' => 14 } }
    let(:given) { [job] }

    it('keeps a job') { expect(clean).to eq [job] }

    context 'with a type it does not know' do
      let(:given) { [job.merge('type' => 'dance')] }

      it('keeps the job without it') { expect(clean).to eq [job.merge('type' => nil)] }
    end

    ['soon', -3, 100_000].each do |days|
      context "with #{days.inspect} for the days" do
        let(:given) { [job.merge('days_after_sowing' => days)] }

        it('keeps the job without them') { expect(clean).to eq [job.merge('days_after_sowing' => nil)] }
      end
    end

    context 'with a job that has no name' do
      let(:given) { [job.merge('name' => ' ')] }

      it('leaves it out') { expect(clean).to be_empty }
    end

    context 'with two of the same name' do
      let(:given) { [job, job.merge('name' => 'THIN the seedlings')] }

      it('keeps the first') { expect(clean).to eq [job] }
    end

    [nil, 'thin', { 'name' => 'Thin' }, ['thin', nil]].each do |nonsense|
      context "with #{nonsense.inspect} instead of jobs" do
        let(:given) { nonsense }

        it('does not fail') { expect { clean }.not_to raise_error }
      end
    end
  end

  describe '#same_as?' do
    subject(:same) { described_class.new('type' => type).same_as?(build(:crop_job_step, name: step)) }

    {
      ['thin', 'Thin the seedlings']               => true,
      ['thin', 'Thin the fruit']                   => false,
      ['support', 'Put up supports for the vines'] => true,
      ['pinch_out', 'Pinch off flower buds']       => false,
      ['sow_again', 'Sow another batch']           => true,
      ['other', 'Water regularly']                 => false
    }.each do |(kind, name), expected|
      context "with #{kind} and a step called #{name}" do
        let(:type) { kind }
        let(:step) { name }

        it("is #{expected}") { expect(same).to be expected }
      end
    end
  end
end
