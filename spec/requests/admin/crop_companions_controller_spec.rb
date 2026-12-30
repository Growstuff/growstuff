# frozen_string_literal: true

require 'rails_helper'

describe Admin::CropCompanionsController do
  let(:crop) { create(:tomato) }
  let(:other_crop) { create(:maize) }
  let!(:companion) { CropCompanion.create!(crop_a: crop, crop_b: create(:chard)) }
  let(:params) { { crop_companion: { crop_b_id: other_crop.id, source_url: 'https://example.com' } } }

  def list_companions = get(admin_crop_crop_companions_path(crop))
  def new_companion = get(new_admin_crop_crop_companion_path(crop))
  def add_companion = post(admin_crop_crop_companions_path(crop), params:)
  def delete_companion = delete(admin_crop_crop_companion_path(crop, companion))

  shared_examples 'no access to companions' do
    it 'does not show the list' do
      list_companions
      expect(response).to have_http_status(:redirect)
    end

    it 'does not show the form' do
      new_companion
      expect(response).to have_http_status(:redirect)
    end

    it 'does not add one' do
      expect { add_companion }.not_to change(CropCompanion, :count)
    end

    it 'does not delete one' do
      expect { delete_companion }.not_to change(CropCompanion, :count)
    end
  end

  context 'without signing in' do
    it_behaves_like 'no access to companions'

    it 'asks them to sign in' do
      list_companions
      expect(response).to redirect_to new_member_session_path
    end
  end

  context 'with a member who is not a crop wrangler' do
    before { sign_in create(:member) }

    it_behaves_like 'no access to companions'
  end

  %i(crop_wrangling_member admin_member).each do |role|
    context "with a #{role.to_s.humanize.downcase}" do
      before { sign_in create(role) }

      it 'shows the list' do
        list_companions
        expect(response.body).to include 'chard'
      end

      it 'shows the form' do
        new_companion
        expect(response).to have_http_status(:ok)
      end

      it 'adds one' do
        expect { add_companion }.to change { crop.crop_companions.count }.by(1)
      end

      it 'deletes one' do
        expect { delete_companion }.to change { crop.crop_companions.count }.by(-1)
      end
    end
  end
end
