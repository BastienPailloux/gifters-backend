# frozen_string_literal: true

# Single use sign in link sent by e-mail ("lien magique"), valid 15 minutes.
# The raw token only lives in the e-mail; the database keeps its digest.
class MagicLinkToken < ApplicationRecord
  VALIDITY = 15.minutes

  belongs_to :user

  scope :usable, -> { where(used_at: nil).where('expires_at > ?', Time.current) }

  def self.digest(raw_token)
    OpenSSL::Digest::SHA256.hexdigest(raw_token.to_s)
  end

  # Creates a token for the user and returns the raw value to put in the link.
  def self.issue_for(user)
    raw_token = SecureRandom.urlsafe_base64(32)
    create!(user: user, token_digest: digest(raw_token), expires_at: VALIDITY.from_now)
    raw_token
  end

  # Pending token, not consumed (for the confirmation page).
  def self.find_usable(raw_token)
    return if raw_token.blank?

    usable.includes(:user).find_by(token_digest: digest(raw_token))&.then do |token|
      token if token.user.active_for_authentication?
    end
  end

  # Marks the token as used and returns its user, or nil if the token is
  # unknown, expired, already used or its user can no longer sign in. The
  # conditional UPDATE makes two concurrent clicks consume it only once.
  def self.consume(raw_token)
    token = find_usable(raw_token)
    return unless token

    # Atomic on purpose (no read-then-write): skipping validations is fine here.
    consumed = usable.where(id: token.id).update_all(used_at: Time.current, updated_at: Time.current) # rubocop:disable Rails/SkipsModelValidations
    return unless consumed == 1

    # The link was received at this address: it proves it.
    token.user.tap { |user| user.confirm unless user.confirmed? }
  end
end
