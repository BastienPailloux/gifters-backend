# frozen_string_literal: true

# Single use sign in link sent by e-mail ("lien magique"), valid 15 minutes.
# The raw token only lives in the e-mail; the database keeps its digest.
#
# Sent from an invitation page (GIF-13), it carries the invitation (joined once signed
# in, even from another browser) and may be a sign up link: an address without account
# (user nil, email set), whose account is created when the link is used.
class MagicLinkToken < ApplicationRecord
  VALIDITY = 15.minutes

  belongs_to :user, optional: true
  belongs_to :invitation, optional: true

  scope :usable, -> { where(used_at: nil).where('expires_at > ?', Time.current) }

  def self.digest(raw_token)
    OpenSSL::Digest::SHA256.hexdigest(raw_token.to_s)
  end

  def self.normalize_email(email)
    email.to_s.strip.downcase.presence
  end

  # Creates a token for the user and returns the raw value to put in the link.
  def self.issue_for(user, invitation: nil)
    issue(user: user, invitation: invitation)
  end

  # Sign up link for an address without account, sent from an invitation.
  def self.issue_for_sign_up(email, invitation:)
    issue(email: normalize_email(email), invitation: invitation)
  end

  def self.issue(**attributes)
    raw_token = SecureRandom.urlsafe_base64(32)
    create!(**attributes, token_digest: digest(raw_token), expires_at: VALIDITY.from_now)
    raw_token
  end
  private_class_method :issue

  # Pending token, not consumed (for the confirmation page).
  def self.find_usable(raw_token)
    return if raw_token.blank?

    usable.includes(:user, :invitation).find_by(token_digest: digest(raw_token))&.then do |token|
      token if token.account.nil? ? token.sign_up? : token.account.active_for_authentication?
    end
  end

  # Marks the token as used and returns its user, or nil if the token is
  # unknown, expired, already used or its user can no longer sign in. The
  # conditional UPDATE makes two concurrent clicks consume it only once.
  # A sign up token creates the account (name required, the token stays
  # usable without it).
  def self.consume(raw_token, name: nil, locale: nil)
    token = find_usable(raw_token)
    return unless token
    return if token.account.nil? && name.to_s.strip.empty?

    transaction do
      next unless claimed?(token)

      user = token.account || token.create_account!(name: name, locale: locale)
      raise ActiveRecord::Rollback unless user&.active_for_authentication?

      # The link was received at this address: it proves it.
      user.tap(&:confirm_by_magic_link!)
    end
  end

  # Atomic on purpose (no read-then-write): skipping validations is fine here.
  def self.claimed?(token)
    usable.where(id: token.id).update_all(used_at: Time.current, updated_at: Time.current) == 1 # rubocop:disable Rails/SkipsModelValidations
  end
  private_class_method :claimed?

  def sign_up?
    user_id.nil? && email.present?
  end

  # The user of the link: for a sign up link, the account created meanwhile with
  # this address (e.g. through Google), if any.
  def account
    return user if user

    @account ||= User.find_by(email: email) if email
  end

  # The account of a sign up link. Created at the same moment by someone else (e.g.
  # through Google with this address): that account, nil if it cannot sign in.
  def create_account!(name:, locale:)
    user = User.new_without_password(email: email, name: name.to_s.strip, account_type: 'standard',
                                     locale: locale.presence || I18n.locale.to_s)
    user.skip_confirmation!
    # Savepoint: a unique violation must not abort the transaction of consume.
    self.class.transaction(requires_new: true) { user.save! }
    user
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
    raise unless User.exists?(email: email)

    User.find_by(email: email)
  end
end
