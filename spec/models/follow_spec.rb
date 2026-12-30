# frozen_string_literal: true

require 'spec_helper'

describe Follow do
  before do
    @member1 = create(:member)
    @member2 = create(:member)
  end

  it "notifies the member followed when a follow is created" do
    expect do
      described_class.create(follower_id: @member1.id, followed_id: @member2.id)
    end.to change { @member2.notifications.count }.by(1)
  end

  it "says who followed in the notification" do
    described_class.create(follower_id: @member1.id, followed_id: @member2.id)
    expect(@member2.notifications.first.actor).to eq @member1
  end

  it "does not start a private message" do
    expect do
      described_class.create(follower_id: @member1.id, followed_id: @member2.id)
    end.not_to change(Message, :count)
  end

  it "takes its notification with it when the follow is deleted" do
    follow = described_class.create(follower_id: @member1.id, followed_id: @member2.id)
    expect { follow.destroy }.to change { @member2.notifications.count }.by(-1)
  end

  it "does not delete any members when follow is deleted" do
    expect do
      follow = described_class.create(follower_id: @member1.id, followed_id: @member2.id)
      follow.destroy
    end.not_to change(Member, :count)
  end

  context "when follow is created" do
    before do
      @follow = described_class.create(follower_id: @member1.id, followed_id: @member2.id)
    end

    it "does not duplicate follows" do
      expect(described_class.create(follower_id: @member1.id, followed_id: @member2.id)).not_to be_valid
    end

    it "lists users in following/follower collections when follow is created" do
      expect(@member1.followed).to include(@member2)
      expect(@member2.followers).to include(@member1)
    end

    it "noes longer list users in following/follower collections when follow is deleted" do
      @follow.destroy
      expect(@member1.followed).not_to include(@member2)
      expect(@member2.followers).not_to include(@member1)
    end
  end

  context "when either member's account is deleted" do
    let(:follower) { create(:member) }
    let(:followed) { create(:member) }

    before { described_class.create!(follower:, followed:) }

    it "goes with the follower" do
      follower.discard
      expect(described_class.all).to be_empty
    end

    it "goes with the member followed" do
      followed.discard
      expect(described_class.all).to be_empty
    end

    it "comes back if the account does" do
      followed.discard
      followed.undiscard
      expect(follower.followed).to eq [followed]
    end
  end
end
