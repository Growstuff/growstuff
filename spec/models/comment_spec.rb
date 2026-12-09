# frozen_string_literal: true

require 'rails_helper'

describe Comment do
  context "basic" do
    let(:comment) { create(:comment) }

    it "belongs to a post" do
      comment.commentable.should be_an_instance_of Post
    end

    it "belongs to an author" do
      comment.author.should be_an_instance_of Member
    end
  end

  shared_examples 'a thing that can be commented on' do
    it 'tells its author' do
      expect { create(:comment, commentable:) }.to change { commentable.author.notifications.count }.by(1)
    end

    it 'counts the comment' do
      expect { create(:comment, commentable:) }.to change { commentable.reload.comments_count }.by(1)
    end

    it 'has a subject and an author for the notification' do
      expect([commentable.subject, commentable.author]).to match [be_present, be_a(Member)]
    end
  end

  describe 'on a seed' do
    let(:commentable) { create(:seed) }

    it_behaves_like 'a thing that can be commented on'
  end

  describe 'on an observation' do
    let(:commentable) { create(:observation) }

    it_behaves_like 'a thing that can be commented on'
  end

  describe 'on a job' do
    let(:commentable) { create(:job) }

    it_behaves_like 'a thing that can be commented on'
  end

  describe 'on a day' do
    let(:commentable) { DayUpdate.from_key(DayUpdate.key(create(:member).id, Date.new(2026, 10, 12))) }

    it_behaves_like 'a thing that can be commented on'
  end

  describe 'on something that cannot be commented on' do
    subject(:comment) { build(:comment, commentable: create(:crop)) }

    it { is_expected.not_to be_valid }
  end

  describe '.version' do
    before { allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new) }

    it 'stays the same until there is a comment' do
      first = described_class.version
      expect(described_class.version).to eq first
    end

    it 'changes when a comment is made' do
      before = described_class.version
      create(:comment)
      expect(described_class.version).not_to eq before
    end
  end

  context "notifications" do
    let(:comment) { create(:comment) }
    let(:notification) { comment.commentable.author.notifications.first }

    it "notifies the author of a post commented on" do
      expect { create(:comment) }.to change(Noticed::Notification, :count).by(1)
    end

    it "notifies the owner of a planting commented on" do
      planting = create(:planting)
      expect { create(:comment, commentable: planting) }.to change { planting.owner.notifications.count }.by(1)
    end

    it "says who commented" do
      comment
      expect(notification.actor).to eq comment.author
    end

    it "is about what was commented on" do
      comment
      expect(notification.event.record).to eq comment.commentable
    end

    it "keeps the comment" do
      comment
      expect(notification.comment).to eq comment
    end

    it "is a comment" do
      comment
      expect(notification.kind).to eq 'comment'
    end

    it "doesn't notify you of your own comment" do
      @m = create(:member)
      @p = create(:post, author: @m)
      expect do
        create(:comment, commentable: @p, author: @m)
      end.not_to change(Noticed::Notification, :count)
    end

    it "does not send a message to the inbox" do
      expect { comment }.not_to change(Mailboxer::Message, :count)
    end

    it "takes its notification with it when the comment is deleted" do
      comment
      expect { comment.destroy }.to change(Noticed::Notification, :count).by(-1)
    end
  end

  context "when the post author has blocked the comment author" do
    let(:post_author) { create(:member) }
    let(:comment_author) { create(:member) }
    let(:post) { create(:post, author: post_author) }

    before do
      post_author.blocks.create(blocked: comment_author)
    end

    it "is not valid" do
      comment = build(:comment, commentable: post, author: comment_author)
      expect(comment).not_to be_valid
    end
  end

  context "ordering" do
    before do
      @m = create(:member)
      @p = create(:post, author: @m)
      @c1 = create(:comment, commentable: @p, author: @m)
      @c2 = create(:comment, commentable: @p, author: @m)
    end

    it 'has a scope for ASC order for displaying on post page' do
      described_class.post_order.should eq [@c1, @c2]
    end
  end

  describe 'updating author spam score' do
    let(:member) { create(:member) }
    let(:post) { create(:post) }

    it 'triggers update_spam_score! on author after save' do
      expect(member).to receive(:update_spam_score!)
      create(:comment, author: member, commentable: post)
    end
  end
end
