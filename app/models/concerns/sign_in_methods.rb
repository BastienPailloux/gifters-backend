# frozen_string_literal: true

# How a user signs in besides e-mail + password: Google / Apple identities,
# magic links, and the e-mail confirmation (Devise :confirmable) that
# guards the automatic linking of a provider. Included after `devise` in
# User: its overrides call the Devise modules with super.
module SignInMethods
  extend ActiveSupport::Concern

  included do
    has_many :identities, dependent: :destroy
    has_many :magic_link_tokens, dependent: :delete_all

    before_update :mark_password_set, if: :will_save_change_to_encrypted_password?
    before_update :unconfirm_on_email_change, if: :will_save_change_to_email?
    # Every way of confirming (link, magic link, password reset) goes through it.
    after_update :unlink_identities_on_confirmation, if: :just_confirmed?
  end

  class_methods do
    def new_without_password(**attributes)
      new(**attributes, password: Devise.friendly_token(32), password_set: false)
    end
  end

  # False for an account created through Google or Apple that never chose a
  # password: it signs in with its provider or a magic link. Such an account
  # gets a random password nobody knows (Devise rememberable salts the
  # remember cookie with it), replaced when the user chooses one.
  def password?
    password_set?
  end

  # A provider can be unlinked as long as another way to sign in remains.
  def can_unlink?(identity)
    password? || identities.where.not(id: identity.id).exists?
  end

  # Confirms the address after a magic link was used: it was received there.
  # An unconfirmed account may have been created by someone else with this
  # address (pre-hijacking): its password is discarded, which also ends the
  # sessions and remember cookies salted with it (its providers are unlinked
  # by unlink_identities_on_confirmation). True if the password was discarded.
  def confirm_by_magic_link!
    @password_discarded = !confirmed? && password?
    return false if confirmed?

    if @password_discarded
      self.password = Devise.friendly_token(32)
      self.password_set = false
    end
    skip_confirmation!
    save!(validate: false)
    @password_discarded
  end

  def password_discarded?
    @password_discarded == true
  end

  # A managed profile has no address of its own to confirm.
  def confirmation_required?
    standard? && super
  end

  # The reset link was received at this address: it proves it (saved with
  # the new password, nothing is saved if the password is invalid).
  def reset_password(new_password, new_password_confirmation)
    skip_confirmation! if new_password.present? && !confirmed?
    super
  end

  private

  # The confirmation link only exists in the Rails UI (NEW_UI).
  def send_confirmation_notification?
    super && NewUi.enabled?
  end

  # The new address is not verified (reconfirmable is off, see devise.rb).
  # Links e-mailed to the previous address must not confirm the new one.
  def unconfirm_on_email_change
    self.confirmed_at = nil
    self.confirmation_token = nil
    self.confirmation_sent_at = nil
    magic_link_tokens.where(used_at: nil).delete_all
  end

  def just_confirmed?
    saved_change_to_confirmed_at? && confirmed_at_before_last_save.nil? && confirmed_at.present?
  end

  # Providers linked while the address was not confirmed (e.g. before an
  # e-mail change to someone else's address) may belong to whoever created
  # the account: unlinked when the owner of the address confirms it.
  def unlink_identities_on_confirmation
    identities.destroy_all
  end

  def mark_password_set
    self.password_set = true unless @password_discarded
  end
end
