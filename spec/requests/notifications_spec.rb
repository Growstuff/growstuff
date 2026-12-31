# frozen_string_literal: true

require 'rails_helper'

describe 'Notifications' do
  let(:member) { create(:member) }
  let(:my_post) { create(:post, author: member) }
  let(:notification) { member.notifications.first }

  context 'when signed out' do
    it 'asks to sign in' do
      get notifications_path
      expect(response).to redirect_to new_member_session_path
    end
  end

  context 'when signed in' do
    before { sign_in member }

    describe 'GET index' do
      before { create(:comment, commentable: my_post) }

      it 'is ok' do
        get notifications_path
        expect(response).to have_http_status(:ok)
      end

      it 'links to each line' do
        get notifications_path
        expect(response.body).to include notification_path(notification)
      end

      it 'is ok with none' do
        member.notifications.destroy_all
        get notifications_path
        expect(response).to have_http_status(:ok)
      end
    end

    describe 'GET menu' do
      before { create(:comment, commentable: my_post) }

      it 'is the latest notifications without the page around them' do
        get menu_notifications_path
        expect(response.body).to include notification_path(notification)
      end

      it 'has no layout' do
        get menu_notifications_path
        expect(response.body).not_to include '<html'
      end
    end

    describe 'GET show' do
      let!(:comment) { create(:comment, commentable: my_post) }

      it 'goes to the comment' do
        get notification_path(notification)
        expect(response).to redirect_to post_path(my_post, anchor: 'comments')
      end

      it 'tells the member\'s other pages' do
        expect { get notification_path(notification) }.to have_broadcasted_to(member).from_channel(NotificationsChannel)
      end

      it 'reads the notification' do
        expect { get notification_path(notification) }.to change { member.notifications.unread.count }.by(-1)
      end

      it "reads the others about the same post" do
        create(:comment, commentable: my_post)
        expect { get notification_path(notification) }.to change { member.notifications.unread.count }.by(-2)
      end

      it "leaves those about something else unread" do
        create(:comment, commentable: create(:post, author: member))
        expect { get notification_path(notification) }.to change { member.notifications.unread.count }.by(-1)
      end

      it "is not found for someone else's notification" do
        other = create(:comment, commentable: create(:post)).commentable.author.notifications.first
        get notification_path(other)
        expect(response).to have_http_status(:not_found)
      end
    end

    describe 'GET show for a new follower' do
      let(:follower) { create(:member) }

      before { create(:follow, follower:, followed: member) }

      it 'goes to their profile' do
        get notification_path(notification)
        expect(response).to redirect_to member_path(follower)
      end

      it 'goes to the followers when there are several' do
        create(:follow, follower: create(:member), followed: member)
        get notification_path(notification)
        expect(response).to redirect_to member_followers_path(member)
      end
    end

    describe 'GET show for a mention' do
      let(:mentioning) { create(:post, body: "Hello @#{member.login_name}") }

      before { mentioning }

      it 'goes to the post' do
        get notification_path(notification)
        expect(response).to redirect_to post_path(mentioning)
      end
    end

    describe 'GET show for a year in the garden' do
      let(:summary) { create(:year_summary, member:) }

      before do
        create(:cropbot)
        YearSummaryNotifier.with(record: summary).deliver(member)
      end

      it 'goes to the year' do
        get notification_path(notification)
        expect(response).to redirect_to member_year_summary_path(member, '2026')
      end

      it 'goes to the notifications when the year is gone' do
        summary.delete
        get notification_path(notification)
        expect(response).to redirect_to notifications_path
      end
    end

    describe 'POST read_all' do
      before do
        create(:comment, commentable: my_post)
        create(:comment, commentable: create(:post, author: member))
      end

      it 'reads them all' do
        expect { post read_all_notifications_path }.to change { member.notifications.unread.count }.from(2).to(0)
      end

      it 'tells the member\'s other pages' do
        expect { post read_all_notifications_path }.to have_broadcasted_to(member).from_channel(NotificationsChannel)
      end

      it 'goes back to the notifications' do
        post read_all_notifications_path
        expect(response).to redirect_to notifications_path
      end
    end
  end
end
