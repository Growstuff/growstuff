# frozen_string_literal: true

require 'rails_helper'

describe NotificationGroup do
  let(:member) { create(:member) }
  let(:post) { create(:post, author: member) }

  # Read each time, as marking a group read changes what the next read finds.
  def groups
    described_class.page_for(member)
  end

  context 'with comments on one post by different members' do
    let!(:commenters) { create_list(:member, 3) }

    before { commenters.each { |commenter| create(:comment, commentable: post, author: commenter) } }

    it 'makes them one line' do
      expect(groups.size).to eq 1
    end

    it 'counts them' do
      expect(groups.first.count).to eq 3
    end

    it 'names the two who commented last' do
      expect(groups.first.actors).to eq [commenters[2], commenters[1]]
    end

    it 'counts the people' do
      expect(groups.first.actor_count).to eq 3
    end

    it 'is about the post' do
      expect(groups.first.topic).to eq post
    end

    it 'is unread' do
      expect(groups.first).to be_unread
    end
  end

  context 'with a member who commented twice' do
    let(:commenter) { create(:member) }

    before { 2.times { create(:comment, commentable: post, author: commenter) } }

    it 'counts both comments' do
      expect(groups.first.count).to eq 2
    end

    it 'counts them as one person' do
      expect(groups.first.actor_count).to eq 1
    end
  end

  context 'with comments on two posts' do
    before do
      create(:comment, commentable: post)
      create(:comment, commentable: create(:post, author: member))
    end

    it 'has a line for each' do
      expect(groups.size).to eq 2
    end

    it 'has the one with the latest comment first' do
      expect(groups.first.topic).not_to eq post
    end
  end

  context 'with a comment and a follow' do
    before do
      create(:comment, commentable: post)
      create(:follow, follower: create(:member), followed: member)
    end

    it 'has a line for each kind' do
      expect(groups.map(&:kind)).to contain_exactly('comment', 'follow')
    end

    it 'has no topic for the follow' do
      expect(groups.find { |group| group.kind == 'follow' }.topic).to be_nil
    end
  end

  context 'with a comment after the others were read' do
    before do
      create(:comment, commentable: post)
      groups.first.mark_as_read
      create(:comment, commentable: post)
    end

    it 'is a line of its own' do
      expect(groups.size).to eq 2
    end

    it 'has the new comment as unread' do
      expect(groups.first).to be_unread
    end

    it 'has the read ones read' do
      expect(groups.last).to be_read
    end
  end

  context 'with more lines than fit on a page' do
    let(:page) { described_class.page_for(member, page: 2, per_page: 2) }

    before { 3.times { create(:comment, commentable: create(:post, author: member)) } }

    it 'knows how many lines there are' do
      expect(page.total_entries).to eq 3
    end

    it 'has the rest on the next page' do
      expect(page.size).to eq 1
    end
  end

  describe '.unread_count' do
    before do
      create(:comment, commentable: post)
      create(:comment, commentable: post)
      create(:comment, commentable: create(:post, author: member))
    end

    it 'counts lines, not notifications' do
      expect(described_class.unread_count(member)).to eq 2
    end

    it 'is zero once they are read' do
      member.notifications.mark_as_read
      expect(described_class.unread_count(member)).to eq 0
    end
  end

  describe '.containing' do
    let(:other_post) { create(:post, author: member) }

    before do
      create_list(:comment, 2, commentable: post)
      create(:comment, commentable: other_post)
    end

    it 'finds all those about the same thing' do
      expect(described_class.containing(member.notifications.first).count).to eq 2
    end
  end

  describe '#mark_as_read' do
    before do
      create(:comment, commentable: post)
      create(:comment, commentable: create(:post, author: member))
      groups.first.mark_as_read
    end

    it 'reads the notifications in the group' do
      expect(groups.first).to be_read
    end

    it 'leaves the others unread' do
      expect(groups.last).to be_unread
    end
  end

  describe '#delete' do
    before do
      create_list(:comment, 2, commentable: post)
      create(:comment, commentable: create(:post, author: member))
      groups.last.delete
    end

    it 'deletes the notifications in the group' do
      expect(member.notifications.count).to eq 1
    end
  end
end
