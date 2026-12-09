# frozen_string_literal: true

require 'rails_helper'

describe 'Private messages', :js do
  let(:member) { create(:member) }
  let(:other) { create(:member, login_name: 'beyonce') }

  before do
    create(:conversation, sender: other, recipient: member, subject: 'something i want to say', body: 'this is the body')
    login_as member
    visit conversations_path
  end

  it_behaves_like 'is accessible'

  it 'lists the conversation' do
    expect(page).to have_content 'something i want to say'
  end

  describe 'opening a conversation' do
    before { click_link 'something i want to say' }

    it 'shows the message' do
      expect(page).to have_content 'this is the body'
    end

    it 'shows who sent it' do
      expect(page).to have_link 'beyonce'
    end

    it 'adds a reply to the thread' do
      fill_in 'pm-reply-body', with: 'i like this too'
      click_button 'Send'
      expect(page).to have_css '.pm-message.mine', text: 'i like this too'
    end

    it 'moves it to the trash' do
      click_button 'Move to trash'
      expect(page).to have_no_content 'something i want to say'
    end
  end
end
