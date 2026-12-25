# frozen_string_literal: true

require 'rails_helper'

describe 'plantings/_facts' do
  let(:planting) { build(:planting) }
  # Only the owner, with the feature on, is shown a planting's short code.
  let(:code_visible) { true }

  before do
    allow(planting).to receive_messages(heat_so_far:, heat_needed:)
    allow(view).to receive_messages(can?: false, planting_code_visible?: code_visible)
    render partial: 'plantings/facts', locals: { planting: }
  end

  context 'when the heat needed is known' do
    let(:heat_so_far) { 412 }
    let(:heat_needed) { 850 }

    it 'explains that these are not calendar days' do
      expect(rendered).to have_css '.plantingheat--help[data-bs-content*="not calendar days"]'
    end

    it 'links to where growing degree days are explained, in a popover that opens on a click' do
      expect(rendered).to have_css '.plantingheat--help[data-bs-trigger="click"][data-bs-html="true"]'
      expect(rendered).to have_css '.plantingheat--help[data-bs-content*="https://en.wikipedia.org/wiki/Growing_degree-day"]'
    end

    it 'shows the heat so far out of what is needed' do
      expect(rendered).to have_css '.plantingheat .plantingfact--heat', text: '412'
      expect(rendered).to have_css '.plantingheat', text: 'of about 850 needed'
    end
  end

  context 'when the heat needed is not known' do
    let(:heat_so_far) { 412 }
    let(:heat_needed) { nil }

    it 'still shows the heat so far' do
      expect(rendered).to have_css '.plantingheat', text: "412 so far; how many it needs isn't known"
    end
  end

  context 'when there is no weather for the planting' do
    let(:heat_so_far) { nil }
    let(:heat_needed) { 850 }

    it 'shows no card' do
      expect(rendered).to have_no_css '.plantingheat'
    end
  end

  context 'when the planting has a short code' do
    let(:planting) { build(:planting, short_code: 'ab12') }
    let(:heat_so_far) { nil }
    let(:heat_needed) { nil }

    it 'explains it can be written on a plant label' do
      expect(rendered).to have_css '.plantingshortcode--help[data-bs-content*="plant label"]'
    end

    context 'when the viewer is not the owner' do
      let(:code_visible) { false }

      it 'shows no short code card, or help for it' do
        expect(rendered).to have_no_css '.plantingfact--shortcode'
        expect(rendered).to have_no_css '.plantingshortcode--help'
      end
    end
  end

  context 'when it grew in partial shade' do
    let(:planting) { build(:planting, sunniness: 'semi-shade') }
    let(:heat_so_far) { nil }
    let(:heat_needed) { nil }

    it 'says so in words under the icon' do
      expect(rendered).to have_css '.plantingfact--sunicon-semi-shade'
      expect(rendered).to have_css '.plantingfact--sunniness', text: 'partial shade'
    end
  end

  context 'when the sun is not set' do
    let(:planting) { build(:planting, sunniness: nil, slug: 'a-planting') }
    let(:heat_so_far) { nil }
    let(:heat_needed) { nil }

    it 'is muted for someone who cannot edit it' do
      expect(rendered).to have_no_css '.origin-unanswered .plantingfact--sunniness'
    end

    context 'when the viewer can edit the planting' do
      before do
        allow(view).to receive(:can?).and_return(true)
        render partial: 'plantings/facts', locals: { planting: }
      end

      it 'prompts in the same orange as "Grown from"' do
        expect(rendered).to have_css '.origin-unanswered .origin-badge', text: '?'
        expect(rendered).to have_css '.origin-unanswered .plantingfact--sunniness'
      end
    end
  end

  context 'when its parent seed has a variety' do
    let(:seed) { create(:seed, variety: 'Brandywine') }
    let(:planting) { create(:planting, parent_seed: seed) }
    let(:heat_so_far) { nil }
    let(:heat_needed) { nil }

    it 'shows the variety' do
      expect(rendered).to have_css '.plantingvariety .plantingfact--variety', text: 'Brandywine'
    end

    it 'links to the seed' do
      expect(rendered).to have_link 'from the seed packet', href: seed_path(seed)
    end
  end

  context 'with a variety and no parent seed' do
    let(:planting) { build(:planting, variety: 'Roma', parent_seed: nil) }
    let(:heat_so_far) { nil }
    let(:heat_needed) { nil }

    it 'shows the variety' do
      expect(rendered).to have_css '.plantingvariety .plantingfact--variety', text: 'Roma'
    end

    it 'does not link to a seed packet' do
      expect(rendered).to have_no_css '.plantingvariety a'
    end
  end

  context 'when the variety differs from its parent seed' do
    let(:planting) { build(:planting, variety: 'Roma', parent_seed: build_stubbed(:seed, variety: 'Brandywine')) }
    let(:heat_so_far) { nil }
    let(:heat_needed) { nil }

    it 'does not attribute the variety to the packet' do
      expect(rendered).to have_no_css '.plantingvariety a'
    end
  end

  context 'when its parent seed has no variety' do
    let(:planting) { build(:planting, parent_seed: build_stubbed(:seed, variety: nil)) }
    let(:heat_so_far) { nil }
    let(:heat_needed) { nil }

    it 'shows no variety card' do
      expect(rendered).to have_no_css '.plantingvariety'
    end
  end
end
