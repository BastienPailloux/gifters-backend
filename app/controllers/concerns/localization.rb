# frozen_string_literal: true

# Locale of each HTML request (see LocalePreference): the user's locale, the
# `locale` cookie (set by LocalesController), the Accept-Language header,
# French by default. Included in ApplicationController; the Devise
# controllers of the JSON API inherit from it too and skip it, so their
# messages keep the default locale.
module Localization
  extend ActiveSupport::Concern

  COOKIE = :locale

  included do
    around_action :switch_locale
  end

  private

  def switch_locale(&)
    I18n.with_locale(preferred_locale, &)
  end

  def preferred_locale
    LocalePreference.resolve(user: locale_of_signed_in_user,
                             cookie: cookies[COOKIE],
                             accept_language: request.headers['Accept-Language'])
  end

  # The Devise screens are for signed out visitors; asking Warden for the
  # user there would run the sign in strategies before Devise does.
  def locale_of_signed_in_user
    current_user&.locale unless devise_controller?
  end
end
