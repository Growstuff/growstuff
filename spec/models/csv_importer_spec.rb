# frozen_string_literal: true

require 'rails_helper'

describe CsvImporter do
  describe '#import_crop' do
    subject(:import_crop) { described_class.new.import_crop(row) }

    let(:crop) { create(:tomato) }
    let(:variety) { create(:roma, parent: crop) }
    let(:row) { [crop.name, crop.en_wikipedia_url, variety.name] }

    before { create(:cropbot) }

    it 'raises a validation error for a circular hierarchy' do
      expect { import_crop }.to raise_error(ActiveRecord::RecordInvalid) { |error|
        expect(error.record.errors.of_kind?(:parent, :circular_crop_hierarchy)).to be(true)
      }
    end

    it 'does not persist the circular parent relationship' do
      begin
        import_crop
      rescue ActiveRecord::RecordInvalid
        # The invalid row must leave the original parent unchanged.
      end
      expect(crop.reload.parent).to be_nil
    end
  end
end
