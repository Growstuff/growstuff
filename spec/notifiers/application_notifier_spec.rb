# frozen_string_literal: true

require 'rails_helper'

describe ApplicationNotifier do
  include ActiveJob::TestHelper

  let(:owner) { create(:member) }
  let(:post) { create(:post, author: owner) }

  describe 'delivering to the bell' do
    subject(:comment) { -> { perform_enqueued_jobs { create(:comment, commentable: post) } } }

    it 'tells the member who was commented on' do
      expect { comment.call }.to have_broadcasted_to(owner).from_channel(NotificationsChannel).with(a_hash_including(unread: 1))
    end

    it 'does not tell anyone else' do
      other = create(:member)
      expect { comment.call }.not_to have_broadcasted_to(other).from_channel(NotificationsChannel)
    end
  end
end
