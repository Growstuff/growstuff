# frozen_string_literal: true

require 'rails_helper'

describe SeedsController do
  let(:member) { create(:member) }
  let(:owner) { member }
  let(:template) do
    create(:seed, owner: owner, variety: 'Brandywine', description: 'Keep evenly watered',
                  source: 'seed catalogue', organic: 'certified organic', gmo: 'certified GMO-free',
                  heirloom: 'heirloom', hardiness: 'hardy', days_until_maturity_min: 70,
                  days_until_maturity_max: 90, row_spacing: 45, sow_months: [3, 4],
                  how_to_sow: 'Sow under cover', germination_days_min: 7, germination_days_max: 14,
                  quantity: 42, saved_at: Date.new(2025, 9, 1), plant_before: Date.new(2028, 12, 31),
                  batch_number: 'OLD-PACKET', tradable_to: 'internationally')
  end
  let(:page) { Capybara.string(response.body) }

  describe 'GET /seeds/new with copy_from' do
    before do
      sign_in member
      get new_seed_path(copy_from: template.to_param)
    end

    it('renders the new seed form') { expect(page).to have_css('form#new_seed') }

    %w(crop_id variety days_until_maturity_min days_until_maturity_max row_spacing
       germination_days_min germination_days_max).each do |field|
      it "prefills the #{field} input" do
        expect(page).to have_css("input[name='seed[#{field}]'][value='#{template.public_send(field)}']", visible: :all)
      end
    end

    %w(description how_to_sow).each do |field|
      it "prefills the #{field} text area" do
        expect(page).to have_css("textarea[name='seed[#{field}]']", text: template.public_send(field))
      end
    end

    %w(source organic gmo heirloom hardiness).each do |field|
      it "selects the template’s #{field}" do
        expect(page).to have_css("select[name='seed[#{field}]'] option[selected][value='#{template.public_send(field)}']")
      end
    end

    it 'prefills the months to sow' do
      expect(page.all('input[name="seed[sow_months][]"][checked]').pluck(:value)).to eq(%w(3 4))
    end

    %w(quantity saved_at plant_before_year batch_number finished_at).each do |field|
      it "leaves #{field} blank" do
        expect(page.find("input[name='seed[#{field}]']")[:value]).to be_blank
      end
    end

    it 'does not share the new packet by default' do
      expect(page).to have_css('select[name="seed[tradable_to]"] option[selected][value="nowhere"]')
    end

    context 'with a finished seed' do
      let(:template) { create(:finished_seed, owner: owner) }

      it 'starts the new packet unfinished' do
        expect(page).to have_no_css('input[name="seed[finished]"][checked]')
      end

      it 'leaves the finished date blank' do
        expect(page.find_field('seed_finished_at')[:value]).to be_blank
      end
    end

    context 'with another member’s seed' do
      let(:owner) { create(:member) }

      it 'allows copying its growing details' do
        expect(page).to have_css('input[name="seed[variety]"][value="Brandywine"]')
      end
    end
  end

  it 'does not save a packet until the form is submitted' do
    sign_in member
    template
    expect { get new_seed_path(copy_from: template.to_param) }.not_to change(Seed, :count)
  end

  describe 'the seed actions menu' do
    before { sign_in member }

    shared_examples 'a copy action' do
      before { get seed_path(template) }

      it 'links to a prefilled new seed form' do
        expect(page).to have_link(href: new_seed_path(copy_from: template.to_param))
      end
    end

    it_behaves_like 'a copy action'

    context 'with a finished seed' do
      let(:template) { create(:finished_seed, owner: owner) }

      it_behaves_like 'a copy action'
    end

    context 'with another member’s seed' do
      let(:owner) { create(:member) }

      it_behaves_like 'a copy action'

      it 'does not offer editing' do
        get seed_path(template)
        expect(page).to have_no_link(href: edit_seed_path(template))
      end
    end
  end

  context 'without signing in' do
    it 'does not offer copying' do
      get seed_path(template)
      expect(page).to have_no_link(href: new_seed_path(copy_from: template.to_param))
    end

    it 'requires signing in to open a copy' do
      get new_seed_path(copy_from: template.to_param)
      expect(response).to redirect_to(new_member_session_path)
    end
  end

  context 'with a missing template' do
    it 'returns not found' do
      sign_in member
      get new_seed_path(copy_from: 'missing-seed')
      expect(response).to have_http_status(:not_found)
    end
  end
end
