# frozen_string_literal: true

require 'rails_helper'

describe 'The notification bell', :js do
  include ActiveJob::TestHelper

  let(:member) { create(:member) }
  let(:post) { create(:post, author: member) }

  before do
    login_as member
    visit root_path
  end

  it 'has no number when nothing is unread' do
    expect(page).to have_no_css '.notification-bell .badge', visible: :visible
  end

  it 'shows a new notification without reloading the page' do
    # Give the page a moment to connect, as a comment made before it has would be there when it loads.
    expect(page).to have_css '.notification-bell', visible: :all
    sleep 1
    perform_enqueued_jobs { create(:comment, commentable: post) }
    expect(page).to have_css '.notification-bell .badge', text: '1'
  end
end
