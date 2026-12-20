# frozen_string_literal: true

# Anonymous visitor of a shared wish list link (GIF-14). A guest never gets a Devise
# session: the signed cookie below is its only identity. A cookie that is missing,
# forged (unsigned) or pointing at a non-guest account is ignored, so a visitor can
# never act on behalf of a standard or managed account.
module CurrentGuest
  extend ActiveSupport::Concern

  COOKIE_KEY = :guest_user_id

  protected

  def current_guest
    return @current_guest if defined?(@current_guest)

    user = User.find_by(id: cookies.signed[COOKIE_KEY])
    @current_guest = user if user&.guest?
  end

  # The guest of the cookie (its name and e-mail updated when given), else a new one
  # remembered by a permanent signed cookie. Raises ActiveRecord::RecordInvalid.
  def find_or_create_guest!(name:, contact_email:)
    attributes = { name: name.to_s.strip.presence, contact_email: contact_email.to_s.strip.downcase.presence }
    return current_guest.tap { |guest| guest.update!(attributes.compact) } if current_guest

    @current_guest = User.create!(attributes.merge(account_type: 'guest')).tap { |guest| remember_guest(guest) }
  end

  private

  def remember_guest(guest)
    cookies.signed.permanent[COOKIE_KEY] = {
      value: guest.id, httponly: true, same_site: :lax, secure: Rails.env.production?
    }
  end
end
