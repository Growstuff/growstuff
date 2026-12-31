# frozen_string_literal: true

require 'rails_helper'

# A post's author is whoever wrote it, whatever the request says.
describe PostsController do
  let(:member) { create(:member) }
  let(:other_member) { create(:member) }

  describe '#create' do
    before do
      sign_in member
      post posts_path, params: { post: { subject: 'Peas', body: 'Up already', author_id: other_member.id } }
    end

    it 'makes the member the author' do
      expect(Post.last.author).to eq member
    end
  end

  describe '#update' do
    let(:existing) { create(:post, author: member) }

    def update_post(body: 'Edited')
      patch post_path(existing), params: { post: { body:, author_id: other_member.id } }
    end

    context 'with their own post' do
      before { sign_in member }

      it 'saves what they changed' do
        update_post
        expect(existing.reload.body).to eq 'Edited'
      end

      it 'does not change the author' do
        update_post
        expect(existing.reload.author).to eq member
      end

      it 'does not count spam in it against someone else' do
        update_post(body: 'casino poker viagra cialis')
        expect(other_member.reload).not_to be_discarded
      end
    end

    context 'with an admin editing it' do
      before do
        sign_in create(:admin_member)
        update_post
      end

      it 'does not change the author' do
        expect(existing.reload.author).to eq member
      end
    end
  end
end
