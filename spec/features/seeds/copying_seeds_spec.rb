# frozen_string_literal: true

require 'rails_helper'

describe 'Copying seeds' do
  let(:member) { create(:member) }
  let(:template) do
    create(:finished_seed, variety: 'Brandywine', quantity: 42, batch_number: 'OLD-PACKET',
                           parent_planting: create(:planting), tradable_to: 'internationally')
  end
  let(:copy) { member.seeds.sole }

  around { |example| Capybara.using_driver(:rack_test) { example.run } }

  before do
    login_as member
    visit seed_path(template)
    find("a[href='#{new_seed_path(copy_from: template.to_param)}']").click
    fill_in 'seed_quantity', with: 24
    find('form#new_seed input[type="submit"]').click
  end

  it('saves a new packet for the current member') { expect(copy.crop).to eq(template.crop) }
  it('keeps the variety') { expect(copy.variety).to eq('Brandywine') }
  it('uses the entered quantity') { expect(copy.quantity).to eq(24) }
  it('starts unfinished') { expect(copy.active).to be true }
  it('does not share the packet by default') { expect(copy.tradable_to).to eq('nowhere') }
  it('does not copy the parent planting') { expect(copy.parent_planting).to be_nil }
  it('does not copy the batch number') { expect(copy.batch_number).to be_blank }
  it('assigns a short code') { expect(copy.short_code).to match(Seed::SHORT_CODE_FORMAT) }
  it('generates a new slug') { expect(copy.slug).not_to eq(template.slug) }
  it('leaves the original packet unchanged') { expect(template.reload.quantity).to eq(42) }
end
