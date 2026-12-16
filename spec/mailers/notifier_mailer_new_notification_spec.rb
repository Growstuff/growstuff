# frozen_string_literal: true

require 'rails_helper'

describe NotifierMailer, '#new_notification' do
  include ActiveJob::TestHelper

  let(:owner) { create(:member) }
  let(:post) { create(:post, author: owner) }
  let(:commenter) { create(:member) }
  let(:mail) { ActionMailer::Base.deliveries.last }

  before { ActionMailer::Base.deliveries.clear }

  context 'with a comment on a post' do
    before { perform_enqueued_jobs { create(:comment, commentable: post, author: commenter, body: 'Lovely tomatoes') } }

    it 'is sent to the owner' do
      expect(mail.to).to eq [owner.email]
    end

    it 'says who commented' do
      expect(mail.subject).to include commenter.login_name
    end

    it 'says what was commented on' do
      expect(mail.subject).to include post.subject
    end

    it 'has the comment' do
      expect(mail.body.encoded).to include 'Lovely tomatoes'
    end

    it 'links to the notification' do
      expect(mail.body.encoded).to include "/notifications/#{owner.notifications.first.id}"
    end
  end

  context 'with a new follower' do
    before { perform_enqueued_jobs { create(:follow, follower: commenter, followed: owner) } }

    it 'is sent to the member followed' do
      expect(mail.to).to eq [owner.email]
    end

    it 'says who followed' do
      expect(mail.subject).to include commenter.login_name
    end
  end

  context 'with a mention' do
    before { perform_enqueued_jobs { create(:post, author: commenter, body: "Hello @#{owner.login_name}") } }

    it 'is sent to the member mentioned' do
      expect(mail.to).to eq [owner.email]
    end
  end

  context 'when the owner has turned emails off' do
    let(:owner) { create(:no_email_notifications_member) }

    it 'sends none' do
      expect do
        perform_enqueued_jobs { create(:comment, commentable: post, author: commenter) }
      end.not_to change(ActionMailer::Base.deliveries, :count)
    end

    it 'still notifies them under the bell' do
      perform_enqueued_jobs { create(:comment, commentable: post, author: commenter) }
      expect(owner.notifications.count).to eq 1
    end
  end

  context 'with several comments by different members' do
    before do
      perform_enqueued_jobs do
        create(:comment, commentable: post, author: commenter)
        create(:comment, commentable: post, author: create(:member))
      end
    end

    it 'sends an email for each' do
      expect(ActionMailer::Base.deliveries.size).to eq 2
    end

    it 'says only who commented in each' do
      expect(mail.subject).not_to include 'others'
    end
  end
end
