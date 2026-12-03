# frozen_string_literal: true

require 'rails_helper'

describe RegistrationsController do
  let(:member) { create(:member) }
  let(:session_key) { AccountDeletionConfirmation::SESSION_KEY }

  before do
    request.env['devise.mapping'] = Devise.mappings[:member]
    sign_in member
  end

  describe 'DELETE #destroy' do
    context 'with the correct password' do
      it 'discards the member' do
        delete :destroy, params: { member: { current_password: 'password1' } }
        expect(member.reload).to be_discarded
      end

      it 'returns home' do
        delete :destroy, params: { member: { current_password: 'password1' } }
        expect(response).to redirect_to root_path
      end
    end

    context 'with the wrong password' do
      it 'does not discard the member' do
        delete :destroy, params: { member: { current_password: 'wrong' } }
        expect(member.reload).not_to be_discarded
      end
    end

    context 'without a password or confirmation' do
      it 'does not discard the member' do
        delete :destroy
        expect(member.reload).not_to be_discarded
      end
    end

    context 'with a confirmation' do
      let(:token) { AccountDeletionConfirmation.issue_for(member) }

      before { session[session_key] = token }

      it 'discards the member without a password' do
        delete :destroy
        expect(member.reload).to be_discarded
      end

      it 'clears the session confirmation' do
        delete :destroy
        expect(session[session_key]).to be_nil
      end

      it 'consumes the server-side confirmation' do
        delete :destroy
        expect(AccountDeletionConfirmation.fresh_for(member, token)).not_to exist
      end

      it 'rejects a replayed confirmation' do
        AccountDeletionConfirmation.consume?(member, token)
        delete :destroy
        expect(member.reload).not_to be_discarded
      end

      context 'when it expired' do
        before { AccountDeletionConfirmation.find_by!(member:).update!(expires_at: 1.second.ago) }

        it 'does not discard the member' do
          delete :destroy
          expect(member.reload).not_to be_discarded
        end

        it 'explains how to confirm again' do
          delete :destroy
          expect(assigns(:member).errors[:base]).to include I18n.t('devise_views.delete_confirmation_required')
        end

        it 'still accepts the correct password' do
          delete :destroy, params: { member: { current_password: 'password1' } }
          expect(member.reload).to be_discarded
        end
      end

      context 'when it belongs to another member' do
        let(:token) { AccountDeletionConfirmation.issue_for(create(:member)) }

        it 'does not discard the signed-in member' do
          delete :destroy
          expect(member.reload).not_to be_discarded
        end
      end
    end
  end
end
