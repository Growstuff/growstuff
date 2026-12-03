# frozen_string_literal: true

require './lib/actions/oauth_signup_action'

#
# Handle signup or signin
# from various oauth providers
#
# Heavily overlaps with Authentications controller
#
class OmniauthCallbacksController < Devise::OmniauthCallbacksController
  include BackToSettings

  # Devise calls the action named for the provider.
  Authentication::SIGN_IN_PROVIDERS.each_key do |provider|
    define_method(provider) { create }
  end

  def failure
    return deletion_confirmation_failed if deleting_account?

    flash[:alert] = failure_message
    redirect_to back_to_origin('/')
  end

  private

  def failure_message
    return t('messages.mastodon_instance_invalid') if request.env['omniauth.error.type'] == :invalid_instance
    if request.env['omniauth.strategy']&.name == 'mastodon'
      return t(request.env['omniauth.error.type'] == :access_denied ? 'messages.mastodon_declined' : 'messages.mastodon_failed')
    end

    return t('messages.auth_failed') unless request.env['omniauth.strategy']&.name == 'bluesky'

    case request.env['omniauth.error.type']
    when :request_expired then t('messages.bluesky_expired')
    when :access_denied then t('messages.bluesky_declined')
    else t('messages.bluesky_failed')
    end
  end

  def create
    auth = request.env['omniauth.auth']
    return confirm_account_deletion(auth) if deleting_account?

    action = Growstuff::OauthSignupAction.new

    @authentication = nil

    return redirect_to back_to_origin(apps_tab_path) unless auth
    return connect_to_current_member(action, auth) if current_member

    member = action.find_or_create_from_authorization(auth, tos_agreement: terms_agreed? || nil)
    @authentication = action.establish_authentication(auth, member)

    if action.member_created?
      raise "Invalid provider" unless (%w(flickr) + Authentication::SIGN_IN_PROVIDERS.keys).include?(auth['provider'].to_s)

      session["devise.#{auth['provider']}_data"] = request.env["omniauth.auth"]
      sign_in member
      redirect_to(member.tos_agreement? ? root_path : finish_signup_path(member), notice: t('members.welcome'))
    else
      sign_in_and_redirect member, event: :authentication # this will throw if @user is not activated
      set_flash_message(:notice, :success, kind: auth['provider']) if is_navigational_format?
    end
  rescue Growstuff::OauthSignupAction::InvalidAuthorization
    redirect_to new_member_session_path, alert: t('messages.auth_failed')
  end

  # What they ticked on the form before leaving for the provider, which OmniAuth keeps for the way back.
  def terms_agreed?
    request.env['omniauth.params']&.dig('tos_agreement') == '1'
  end

  def deleting_account?
    request.env['omniauth.params']&.dig('purpose') == 'delete_account'
  end

  def confirm_account_deletion(auth)
    clear_deletion_confirmation
    return deletion_confirmation_failed unless current_member && auth && auth['uid'].present?
    return deletion_confirmation_failed unless Authentication::SIGN_IN_PROVIDERS.key?(auth['provider'])

    uid = Growstuff::OauthSignupAction.new.uid_for(auth)
    return deletion_confirmation_failed if uid.blank? || !current_member.authentications.exists?(provider: auth['provider'], uid:)

    session[AccountDeletionConfirmation::SESSION_KEY] = AccountDeletionConfirmation.issue_for(current_member)
    redirect_to edit_member_registration_path(anchor: 'delete')
  rescue Growstuff::OauthSignupAction::InvalidAuthorization
    deletion_confirmation_failed
  end

  def clear_deletion_confirmation
    AccountDeletionConfirmation.clear(session.delete(AccountDeletionConfirmation::SESSION_KEY))
  end

  def deletion_confirmation_failed
    clear_deletion_confirmation
    redirect_to edit_member_registration_path(anchor: 'delete'), alert: t('devise_views.delete_confirmation_failed')
  end

  # Someone already signed in is adding this account to their own, not signing in as someone else.
  def connect_to_current_member(action, auth)
    taken = Authentication.where(provider: auth['provider'], uid: action.uid_for(auth)).where.not(member_id: current_member.id).exists?
    if taken
      flash[:alert] = t('messages.auth_taken')
    else
      action.establish_authentication(auth, current_member)
      flash[:notice] = t('messages.auth_success')
    end
    redirect_to apps_tab_path
  end
end
