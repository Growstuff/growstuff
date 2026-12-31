# frozen_string_literal: true

require 'rails_helper'

describe MembersHelper do
  let(:member) { build_stubbed(:member, login_name: 'gardener', slug: 'gardener', discarded_at:) }
  let(:discarded_at) { nil }

  describe '#member_name' do
    subject { helper.member_name(member) }

    it { is_expected.to eq 'gardener' }

    context 'when their account is deleted' do
      let(:discarded_at) { Time.current }

      it { is_expected.to eq I18n.t('comments.single.deleted_member') }
    end
  end

  describe '#member_link' do
    subject { helper.member_link(member) }

    it { is_expected.to have_link 'gardener', href: '/members/gardener' }

    context 'when their account is deleted' do
      let(:discarded_at) { Time.current }

      it { is_expected.to eq I18n.t('comments.single.deleted_member') }
    end
  end
end
