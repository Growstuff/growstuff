# frozen_string_literal: true

require 'rails_helper'

# Checked in the whole of the response, as the address of a link to a profile has the member's name in it.
describe 'The name of a member whose account is deleted' do # rubocop:disable RSpec/DescribeClass
  let(:member) { create(:member, login_name: 'departedgardener') }
  let(:other_member) { create(:member) }

  shared_examples 'a page that stops naming them' do
    it 'names them before' do
      get path
      expect(response.body).to include 'departedgardener'
    end

    it 'does not name them after' do
      path
      member.discard
      get path
      expect(response.body).not_to include 'departedgardener'
    end
  end

  describe 'a crop they were the last to edit' do
    let(:crop) { create(:crop) }

    before { PaperTrail.request(whodunnit: member.id.to_s) { crop.update!(description: 'A leafy salad crop.') } }

    it_behaves_like 'a page that stops naming them' do
      let(:path) { crop_path(crop) }
    end

    it_behaves_like 'a page that stops naming them' do
      let(:path) { history_crop_path(crop) }
    end
  end

  describe 'the people someone follows' do
    before { other_member.follows.create!(followed: member) }

    it_behaves_like 'a page that stops naming them' do
      let(:path) { member_follows_path(other_member) }
    end
  end

  describe "someone's followers" do
    before { member.follows.create!(followed: other_member) }

    it_behaves_like 'a page that stops naming them' do
      let(:path) { member_followers_path(other_member) }
    end
  end

  describe 'a garden they help with' do
    let(:garden) { create(:garden, owner: other_member) }

    before { create(:garden_collaborator, garden:, member:) }

    it_behaves_like 'a page that stops naming them' do
      let(:path) { garden_path(garden) }
    end

    context 'when signed in' do
      before { sign_in other_member }

      it_behaves_like 'a page that stops naming them' do
        let(:path) { garden_garden_collaborators_path(garden) }
      end
    end
  end

  describe 'a stall they claimed something from', flipper: :garden_stall do
    let(:stall) { create(:stall, :open, member: other_member, claim_area: 'anywhere') }

    before { create(:claim, member:, stall_seed: create(:stall_seed, stall:)) }

    it_behaves_like 'a page that stops naming them' do
      let(:path) { member_stall_path(other_member) }
    end
  end

  describe 'the feed of comments on a post' do
    let(:post) { create(:post, author: other_member) }

    before { create(:comment, author: member, commentable: post) }

    it_behaves_like 'a page that stops naming them' do
      let(:path) { post_path(post, format: :rss) }
    end
  end

  describe "someone's notifications" do
    before do
      create(:comment, author: member, commentable: create(:post, author: other_member))
      member.follows.create!(followed: other_member)
      sign_in other_member
    end

    it_behaves_like 'a page that stops naming them' do
      let(:path) { notifications_path }
    end
  end

  describe 'the feed of all comments' do
    context 'with one on a day of theirs' do
      before { create(:comment, commentable: DayUpdate.create!(owner: member, day: Date.yesterday)) }

      it_behaves_like 'a page that stops naming them' do
        let(:path) { comments_path(format: :rss) }
      end
    end

    context 'with one on a post of theirs' do
      before do
        create(:comment, commentable: create(:post, author: member))
        create(:comment, body: 'Lovely tomatoes')
        member.discard
        get comments_path(format: :rss)
      end

      it 'still has the others' do
        expect(response.body).to include 'Lovely tomatoes'
      end
    end
  end

  describe 'a conversation with them' do
    let(:conversation) { create(:conversation, sender: member, recipient: other_member) }

    before { sign_in other_member }

    it_behaves_like 'a page that stops naming them' do
      let(:path) { conversation_path(conversation) }
    end

    it 'can still be read' do
      member.discard
      get conversation_path(conversation)
      expect(response.body).to include 'Hello there'
    end
  end

  context 'when signed in as a crop wrangler' do
    before { sign_in create(:crop_wrangling_member) }

    describe 'a crop they added' do
      it_behaves_like 'a page that stops naming them' do
        let(:path) { edit_crop_path(create(:crop, creator: member)) }
      end
    end
  end
end
