# frozen_string_literal: true

require 'rails_helper'

describe 'deleting an account', driver: :rack_test do
  include_context 'signed in member'

  let(:other_member) { create(:member) }

  def delete_account(password: member.password)
    visit edit_member_registration_path
    fill_in 'current_pw_for_delete', with: password
    click_button I18n.t('devise_views.delete_account_button')
  end

  describe 'the settings, from their profile' do
    before do
      visit member_path(member)
      click_link 'Edit profile'
    end

    it 'links to deleting the account' do
      expect(page).to have_link I18n.t('devise_views.delete_account'), href: '#delete'
    end
  end

  shared_examples 'a deletion that is refused' do
    it 'says the password is incorrect' do
      expect(page).to have_content I18n.t('devise_views.delete_password_incorrect')
    end

    it 'does not delete the account' do
      expect(member.reload).not_to be_discarded
    end
  end

  context 'without a password' do
    before { delete_account(password: '') }

    it_behaves_like 'a deletion that is refused'
  end

  context 'with the wrong password' do
    before { delete_account(password: 'wrongpassword') }

    it_behaves_like 'a deletion that is refused'
  end

  context 'with the right password' do
    before { delete_account }

    it 'marks the account as deleted' do
      expect(member.reload).to be_discarded
    end

    it 'signs them out' do
      visit edit_member_registration_path
      expect(page).to have_current_path new_member_session_path
    end

    context 'when they sign in again' do
      before do
        visit new_member_session_path
        fill_in 'Login', with: member.login_name
        fill_in 'Password', with: member.password
        click_button 'Sign in'
      end

      it 'says the account is not active' do
        expect(page).to have_content I18n.t('devise.failure.inactive')
      end
    end
  end

  # Give it the page's `path`. The page is visited before and after the account is deleted.
  shared_examples 'a page that is not found once the account is deleted' do
    it 'is found before' do
      visit path
      expect(page).to have_http_status :ok
    end

    it 'is not found after' do
      path
      delete_account
      visit path
      expect(page).to have_http_status :not_found
    end
  end

  describe 'the page for their profile' do
    let(:path) { member_path(member) }

    it_behaves_like 'a page that is not found once the account is deleted'
  end

  describe 'the page for their garden' do
    let(:path) { garden_path(create(:garden, owner: member)) }

    it_behaves_like 'a page that is not found once the account is deleted'
  end

  describe 'the page for their planting' do
    let(:path) { planting_path(create(:planting, owner: member)) }

    it_behaves_like 'a page that is not found once the account is deleted'
  end

  describe 'the page for their harvest' do
    let(:path) { harvest_path(create(:harvest, owner: member)) }

    it_behaves_like 'a page that is not found once the account is deleted'
  end

  describe 'the page for their seeds' do
    let(:path) { seed_path(create(:seed, owner: member)) }

    it_behaves_like 'a page that is not found once the account is deleted'
  end

  describe 'the page for their post' do
    let(:path) { post_path(create(:post, author: member)) }

    it_behaves_like 'a page that is not found once the account is deleted'
  end

  describe "their comment on someone else's post" do
    let(:post) { create(:post, author: other_member) }

    before do
      create(:comment, author: member, commentable: post)
      delete_account
      visit post_path(post)
    end

    it 'leaves the post and its author' do
      expect(page).to have_content other_member.login_name
    end

    it 'says a deleted member wrote it' do
      expect(page).to have_content I18n.t('comments.single.deleted_member')
    end

    it 'does not name them' do
      expect(page).to have_no_content member.login_name
    end
  end

  describe 'the people someone follows' do
    before do
      other_member.follows.create!(followed: member)
      delete_account
      visit member_follows_path(other_member)
    end

    it 'still names the other member' do
      expect(page).to have_content other_member.login_name
    end

    it 'does not name the deleted member' do
      expect(page).to have_no_content member.login_name
    end
  end

  describe "someone's followers" do
    before do
      member.follows.create!(followed: other_member)
      delete_account
      visit member_followers_path(other_member)
    end

    it 'still names the other member' do
      expect(page).to have_content other_member.login_name
    end

    it 'does not name the deleted member' do
      expect(page).to have_no_content member.login_name
    end
  end

  describe 'the members near a place' do
    let(:member) { create(:member, location: 'Philippines') }
    let(:other_member) { create(:member, location: 'Philippines') }

    before do
      other_member
      delete_account
      visit place_path('Philippines')
    end

    it 'still names the other member' do
      expect(page).to have_content other_member.login_name
    end

    it 'does not name the deleted member' do
      expect(page).to have_no_content member.login_name
    end
  end

  describe 'a crop they added' do
    let(:member) { create(:crop_wrangling_member) }
    let(:crop) { create(:crop, creator: member) }

    before do
      crop
      delete_account
      sign_in create(:crop_wrangling_member)
      visit edit_crop_path(crop)
    end

    it 'is still there' do
      expect(page).to have_content crop.name
    end

    it 'does not name the deleted member' do
      expect(page).to have_no_content member.login_name
    end
  end
end
