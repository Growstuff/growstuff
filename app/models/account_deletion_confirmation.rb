# frozen_string_literal: true

# Sessions use cookies. Keep the authority here so replaying an old cookie
# cannot reuse a confirmation that has already been consumed.
class AccountDeletionConfirmation < ApplicationRecord
  SESSION_KEY = 'account_deletion_confirmation'
  LIFETIME = 10.minutes

  belongs_to :member

  def self.issue_for(member)
    where(expires_at: ..Time.current).delete_all
    token = SecureRandom.hex(32)
    create!(member:, token_digest: Digest::SHA256.hexdigest(token), expires_at: LIFETIME.from_now)
    token
  end

  def self.fresh_for(member, token)
    return none if token.blank?

    where(member:, token_digest: Digest::SHA256.hexdigest(token)).where('expires_at > ?', Time.current)
  end

  def self.consume?(member, token)
    # One SQL statement: even simultaneous requests cannot consume it twice.
    fresh_for(member, token).delete_all == 1
  end

  def self.clear(token)
    where(token_digest: Digest::SHA256.hexdigest(token)).delete_all if token.present?
  end
end
