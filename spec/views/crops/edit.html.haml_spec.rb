# frozen_string_literal: true

require 'rails_helper'

describe "crops/edit" do
  let(:crop) { create(:maize) }

  before do
    controller.stub(:current_user) { create(:crop_wrangling_member) }
    assign(:crop, crop)
    render
  end

  it "shows the creator" do
    expect(rendered).to have_content "Added by #{crop.creator} less than a minute ago."
  end

  context "without a creator" do
    let(:crop) { create(:maize, creator: nil, requester:) }
    let(:requester) { nil }

    it "leaves out who added it" do
      expect(rendered).to have_no_content "Added by"
    end

    context "with a requester" do
      let(:requester) { create(:member) }

      it "shows who requested it" do
        expect(rendered).to have_link requester.login_name
      end
    end
  end

  context "when rejected, without a creator" do
    let(:crop) { create(:rejected_crop, creator: nil) }

    it "shows the status" do
      expect(rendered).to have_content "Status: rejected."
    end
  end
end
