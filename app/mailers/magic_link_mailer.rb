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

  # Sign up link of an invited address without account (GIF-13), in the language of
  # the inviter (the only one we know).
  def sign_up_link(email, raw_token, invitation)
    @invitation = invitation
    @inviter = invitation.created_by
    @group = invitation.group
    @url = magic_link_url(raw_token, **WebOrigin.url_options)

    I18n.with_locale(locale_for(@inviter)) do
      mail(to: email, subject: t('.subject', inviter: @inviter.name, group: @group.name))
    end
  end

  private

  def locale_for(user)
    locale = user.locale.to_s
    I18n.available_locales.map(&:to_s).include?(locale) ? locale : I18n.default_locale
  end
end
