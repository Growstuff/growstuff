# frozen_string_literal: true

require 'rails_helper'

describe Crop do
  describe 'parent validation' do
    subject(:crop) { create(:tomato) }

    it 'allows a crop without a parent' do
      expect(crop).to be_valid
    end

    it 'allows a parent with multiple ancestors' do
      parent = create(:roma, parent: crop)
      expect(build(:crop, parent:)).to be_valid
    end

    it 'rejects itself as its parent' do
      expect(crop.update(parent: crop)).to be(false)
    end

    it 'rejects an unsaved crop as its own parent' do
      unsaved = build(:tomato)
      unsaved.parent = unsaved
      expect(unsaved).not_to be_valid
    end

    it 'rejects a direct variety as its parent' do
      variety = create(:roma, parent: crop)
      expect(crop.update(parent: variety)).to be(false)
    end

    it 'rejects a distant descendant as its parent' do
      variety = create(:roma, parent: crop)
      descendant = create(:crop, parent: variety)
      expect(crop.update(parent_id: descendant.id)).to be(false)
    end

    it 'reports the whole loop on the parent attribute' do
      variety = create(:roma, parent: crop)
      crop.parent = variety
      crop.valid?
      expect(crop.errors.details[:parent]).to include(
        error: :circular_crop_hierarchy, path: 'tomato → roma tomato → tomato'
      )
    end

    it 'rejects a parent whose ancestry already contains a loop' do
      ancestor = create(:roma)
      ancestor.update_column(:parent_id, ancestor.id) # rubocop:disable Rails/SkipsModelValidations
      expect(crop.update(parent: ancestor.reload)).to be(false)
    end

    it 'allows removing a parent' do
      variety = create(:roma, parent: crop)
      expect(variety.update(parent: nil)).to be(true)
    end
  end
end
