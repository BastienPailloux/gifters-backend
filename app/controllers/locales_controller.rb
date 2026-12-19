# frozen_string_literal: true

# Language switcher of the HTML UI (Ruban::LocaleSwitcherComponent): the
# choice is kept in a persistent cookie, and in users.locale when signed in
# (also used by the mailers).
class LocalesController < ApplicationController
  def update
    locale = LocalePreference.available(params[:locale])

    if locale
      cookies.permanent[Localization::COOKIE] = { value: locale.to_s, httponly: true, same_site: :lax }
      current_user&.update(locale: locale.to_s)
    end

    redirect_back_or_to new_ui_root_path, status: :see_other
  end
end
