# frozen_string_literal: true

# "Lien magique": single use sign in link, valid 15 minutes (MagicLinkToken).
class MagicLinkMailer < ApplicationMailer
  default from: 'noreply@gifters.fr'

  def sign_in_link(user, raw_token)
    @user = user
    @url = magic_link_url(raw_token, **WebOrigin.url_options)

    I18n.with_locale(locale_for(user)) do
      mail(to: user.email, subject: t('.subject'))
    end
  end

  private

  def locale_for(user)
    locale = user.locale.to_s
    I18n.available_locales.map(&:to_s).include?(locale) ? locale : I18n.default_locale
  end
end
