# frozen_string_literal: true

class RegistrationsController < Devise::RegistrationsController
  respond_to :json
  helper_method :account_deletion_confirmed?

  prepend_before_action :check_captcha, only: [:create] # Change this to be any actions you want to protect with recaptcha.

  def edit
    @flickr_auth = current_member.auth('flickr')
    @mastodon_auths = current_member.authentications.where(provider: 'mastodon')
    render "edit"
  end

  # Remember which browser signed up, so following the confirmation link in the
  # same one signs them straight in (see ConfirmationsController).
  def create
    super do |member|
      next unless member.persisted? && !member.confirmed?

      session[ConfirmationsController::SIGNED_UP_KEY] = { 'id' => member.id, 'at' => Time.current.to_i }
    end
  end

  # we need this subclassed method so that Devise doesn't force people to
  # change their password every time they want to edit their settings.
  # we also check that they give their current password to change their password or email.
  # Code copied from
  # https://github.com/plataformatec/devise/wiki/How-To:-Allow-users-to-edit-their-account-without-providing-a-password

  def update
    @member = Member.find(current_member.id)

    if needs_password?
      successfully_updated = @member.update_with_password(devise_parameter_sanitizer.sanitize(:account_update))
    else
      # remove the virtual current_password attribute
      # update_without_password doesn't know how to ignore it
      params[:member].delete(:current_password)
      successfully_updated = @member.update_without_password(devise_parameter_sanitizer.sanitize(:account_update))
    end

    if successfully_updated
      @member.update_spam_score!
      set_flash_message :notice, :updated
      # Sign in the member bypassing validation in case their password changed
      sign_in @member, bypass: true
      redirect_to edit_member_registration_path
    else
      render "edit"
    end
  end

  def regenerate_api_token
    current_member.regenerate_api_token
    set_flash_message :notice, :api_token_regenerated
    redirect_to edit_member_registration_path + '#apps'
  end

  def destroy_api_token
    current_member.destroy_api_token
    set_flash_message :notice, :api_token_destroyed
    redirect_to edit_member_registration_path + '#apps'
  end

  def destroy
    token = session.delete(AccountDeletionConfirmation::SESSION_KEY)
    confirmed = AccountDeletionConfirmation.consume?(@member, token)
    AccountDeletionConfirmation.clear(token)

    if confirmed || @member.valid_password?(params.dig(:member, :current_password))
      @member.discard
      redirect_to root_path
    else
      if token.blank? && @member.usable_password?
        @member.errors.add(:current_password, t('devise_views.delete_password_incorrect'))
      else
        @member.errors.add(:base, t('devise_views.delete_confirmation_required'))
      end
      render "edit"
    end
  end

  private

  def needs_password?
    params[:member][:password].present? || params[:member][:password_confirmation].present? || changing_email?
  end

  # Whoever has the email can reset the password, so changing it takes the password too. Someone who has only ever
  # signed in through another site has none to give.
  def changing_email?
    return false unless @member.password_to_change_email? && params[:member].key?(:email)

    !@member.email.casecmp?(Member.normalize_value_for(:email, params[:member][:email]).to_s)
  end

  def account_deletion_confirmed?
    AccountDeletionConfirmation.fresh_for(current_member, session[AccountDeletionConfirmation::SESSION_KEY]).exists?
  end

  # The sign up dialog goes to wherever the server would have redirected. A
  # failure is the responder's 422 with the model's `errors`.
  def respond_with(resource, *args, &)
    options = args.last.is_a?(Hash) ? args.last : {}
    return render json: { location: options[:location] } if request.format.json? && resource.persisted?

    super
  end

  def sign_up_params
    params.require(:member).permit(:login_name, :email, :tos_agreement, :password, :password_confirmation)
  end

  def check_captcha
    return if verify_recaptcha # verify_recaptcha(action: 'signup') for v3

    self.resource = resource_class.new sign_up_params
    resource.validate # Look for any other validation errors besides reCAPTCHA
    set_minimum_password_length

    if request.format.json?
      resource.errors.add(:base, flash[:recaptcha_error].presence || 'Please confirm that you are not a robot')
      flash.discard(:recaptcha_error)
      return render json: { errors: resource.errors }, status: :unprocessable_content
    end

    respond_with_navigational(resource) do
      flash.discard(:recaptcha_error) # We need to discard flash to avoid showing it on the next page reload
      render :new
    end
  end
end
