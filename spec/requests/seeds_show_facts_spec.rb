# frozen_string_literal: true

require 'rails_helper'

# The facts of a packet, as the packet sheet lists them.
describe SeedsController, '#show' do
  include Devise::Test::IntegrationHelpers

  let(:seed) do
    create(:seed, batch_number: 'LYIG0403', organic: 'certified organic', gmo: 'certified GMO-free', heirloom: 'heirloom')
  end
  let(:page) { Capybara.string(response.body) }

  context 'with what the packet claims' do
    before { get seed_path(seed) }

    it('lists the batch number') { expect(page).to have_css('.fact-row .seedfacts--batchnumber', text: 'LYIG0403') }
    it('lists whether it is organic') { expect(page).to have_css('.fact-row .seedfacts--organic', text: 'Certified organic') }
    it('lists whether it is GMO free') { expect(page).to have_css('.fact-row .seedfacts--gmo', text: 'Certified GMO-free') }
    it('names each by a label') { expect(page).to have_css('.packet-facts dt', text: /\A(Batch number|Organic|GMO)\z/, count: 3) }
    it('says what it says, not in muted type') { expect(page).to have_no_css('.fact-row.text-muted .seedfacts--organic') }
  end

  context 'with nothing known' do
    let(:seed) { create(:seed, batch_number: nil, organic: 'unknown', gmo: 'unknown') }

    before { get seed_path(seed) }

    it('says the batch number is not specified') do
      expect(page).to have_css('.fact-row.text-muted .seedfacts--batchnumber', text: 'not specified')
    end

    it('says organic is unknown, quietly') { expect(page).to have_css('.fact-row.text-muted .seedfacts--organic', text: 'Unknown') }
    it('says GMO is unknown, quietly') { expect(page).to have_css('.fact-row.text-muted .seedfacts--gmo', text: 'Unknown') }
  end

  context 'when the grower looks' do
    before do
      sign_in seed.owner
      get seed_path(seed)
    end

    it('has a pencil for each of the new facts') do
      pencils = page.all('.fact-row a.editable', visible: :all).map { |pencil| pencil.text(:all).strip }
      expect(pencils).to include('Edit batch number', 'Edit organic', 'Edit gmo')
    end

    it('edits the batch number as text') { expect(page).to have_css('.fact-row input[name="seed[batch_number]"]', visible: :all) }

    it('edits organic as a choice') do
      expect(page).to have_css('.fact-row select[name="seed[organic]"] option', count: Seed::ORGANIC_VALUES.size, visible: :all)
    end

    it('edits GMO as a choice') do
      expect(page).to have_css('.fact-row select[name="seed[gmo]"] option', count: Seed::GMO_VALUES.size, visible: :all)
    end
  end

  context 'when someone else looks' do
    before do
      sign_in create(:member)
      get seed_path(seed)
    end

    it('has no pencils') { expect(page).to have_no_css('.fact-row a.editable', visible: :all) }
  end

  context 'when bought from retail' do
    let(:seed) { create(:seed, source: 'retail outlet', brand: 'Yates', barcode: '9310428001017') }

    before do
      sign_in create(:member)
      get seed_path(seed)
    end

    it('lists the brand') { expect(page).to have_css('.fact-row .seedfacts--brand', text: 'Yates') }
    it('lists the barcode') { expect(page).to have_css('.fact-row .seedfacts--barcode', text: '9310428001017') }
    it('offers a product lookup in the sidebar') { expect(page).to have_css('.seed-product-lookup [data-react-component="SeedProductLookup"]') }
    it('credits the database and its license') do
      expect(page).to have_css('.seed-product-lookup a[href="https://opendatacommons.org/licenses/odbl/1.0/"]', visible: :all)
    end
    it('groups the licensing details under a summary') do
      expect(page).to have_css('.seed-product-lookup details > summary', text: I18n.t('seeds.ui.product_attribution_summary'))
    end
    it('lists the licensing terms') { expect(page).to have_css('.seed-product-lookup details ul > li', count: 3, visible: :all) }
    it('links the barcode to Open Products Facts in a new tab') do
      expect(page).to have_css('.seedfacts--barcode a[href="https://world.openproductsfacts.org/product/9310428001017"][target="_blank"][rel="noopener noreferrer"]')
    end
  end

  context 'when the grower edits a retail barcode with product corrections enabled', flipper: :open_products_facts_seed_corrections do
    let(:seed) { create(:seed, source: 'retail outlet', barcode: '9310428001017', gmo: 'unknown', variety: nil) }
    let(:lookup_props) { JSON.parse(page.find('.seed-product-lookup [data-react-component="SeedProductLookup"]')['data-props']) }

    before do
      sign_in seed.owner
      get seed_path(seed)
    end

    it('includes the scanner in the inline barcode form') do
      expect(page).to have_css('.fact-row form [data-react-component="BarcodeInlineScanner"]', visible: :all)
    end
    it('allows GMO correction when the value is unknown') { expect(lookup_props['canUpdateGmo']).to be true }
    it('allows brand correction') { expect(lookup_props['canUpdateBrand']).to be true }
    it('allows variety correction when it is blank') { expect(lookup_props['canUpdateVariety']).to be true }
    it('allows front-photo imports') { expect(lookup_props['canAddFrontPhoto']).to be true }
    it('allows back-photo imports') { expect(lookup_props['canAddBackPhoto']).to be true }
    it('allows importing other photos') { expect(lookup_props['canImportPhoto']).to be true }
  end

  context 'when product corrections are off' do
    let(:seed) { create(:seed, source: 'retail outlet', barcode: '9310428001017', gmo: 'unknown', variety: nil) }
    let(:lookup_props) { JSON.parse(page.find('.seed-product-lookup [data-react-component="SeedProductLookup"]')['data-props']) }

    before do
      sign_in seed.owner
      get seed_path(seed)
    end

    it('disables the brand correction') { expect(lookup_props['canUpdateBrand']).to be false }
    it('disables the variety correction') { expect(lookup_props['canUpdateVariety']).to be false }
    it('disables the GMO correction') { expect(lookup_props['canUpdateGmo']).to be false }
    it('still allows photo imports') { expect(lookup_props['canImportPhoto']).to be true }
  end

  context 'when a signed-in non-owner views a retail barcode' do
    let(:seed) { create(:seed, source: 'retail outlet', barcode: '9310428001017', gmo: 'unknown', variety: nil) }
    let(:lookup_props) { JSON.parse(page.find('.seed-product-lookup [data-react-component="SeedProductLookup"]')['data-props']) }

    before do
      sign_in create(:member)
      get seed_path(seed)
    end

    it('does not allow GMO correction') { expect(lookup_props['canUpdateGmo']).to be false }
    it('does not allow brand correction') { expect(lookup_props['canUpdateBrand']).to be false }
    it('does not allow variety correction') { expect(lookup_props['canUpdateVariety']).to be false }
    it('does not allow front-photo imports') { expect(lookup_props['canAddFrontPhoto']).to be false }
    it('does not allow back-photo imports') { expect(lookup_props['canAddBackPhoto']).to be false }
    it('does not allow importing other photos') { expect(lookup_props['canImportPhoto']).to be false }
  end

  context 'when a visitor views a retail barcode' do
    let(:seed) { create(:seed, source: 'retail outlet', barcode: '9310428001017') }

    before { get seed_path(seed) }

    it('does not show the product lookup card') { expect(page).to have_no_css('.seed-product-lookup') }
    it('shows the barcode without linking to Open Products Facts') { expect(page).to have_css('.seedfacts--barcode strong', text: '9310428001017') }
    it('does not link the barcode to Open Products Facts') { expect(page).to have_no_css('.seedfacts--barcode a[href*="openproductsfacts.org"]') }
  end

  context 'when bought from retail but brand and barcode are blank' do
    let(:seed) { create(:seed, source: 'retail outlet', brand: nil, barcode: nil) }

    before { get seed_path(seed) }

    it('marks the brand as unspecified') { expect(page).to have_css('.fact-row.text-muted .seedfacts--brand') }
    it('marks the barcode as unspecified') { expect(page).to have_css('.fact-row.text-muted .seedfacts--barcode') }
    it('does not link an empty barcode') { expect(page).to have_no_css('.seedfacts--barcode a') }
    it('does not show the product lookup card') { expect(page).to have_no_css('.seed-product-lookup') }
  end

  context 'when not bought from retail' do
    let(:seed) { create(:seed, source: 'my own seed saving', brand: 'Yates', barcode: '9310428001017') }

    before do
      sign_in create(:member)
      get seed_path(seed)
    end

    it('shows a brand it has') { expect(page).to have_css('.seedfacts--brand', text: 'Yates') }
    it('links a populated barcode') { expect(page).to have_css('.seedfacts--barcode a', text: '9310428001017') }
  end
end
