class DeviseMailer < Devise::Mailer
  # Configuration par défaut
  default from: 'noreply@gifters.fr'
  layout 'mailer'

  # Redéfinition de la méthode pour la réinitialisation de mot de passe
  def reset_password_instructions(record, token, opts = {})
    # On passe l'URL du frontend comme paramètre pour que le template puisse l'utiliser
    @frontend_url = ENV['FRONTEND_URL'] || 'http://localhost:5173'

    # Inclure le token dans l'email via la variable @token (utilisée dans le template)
    @token = token
    @reset_url = reset_password_url_for(token)

    # Récupérer la préférence de langue de l'utilisateur ou utiliser la langue par défaut
    user_locale = record.locale.presence || I18n.default_locale.to_s

    # S'assurer que la locale est parmi les locales disponibles
    if I18n.available_locales.map(&:to_s).include?(user_locale)
      locale = user_locale
    else
      locale = I18n.default_locale.to_s
    end

    # Rails Logger pour débogage
    Rails.logger.info("DeviseMailer#reset_password_instructions - Using locale: #{locale}")

    # Définir temporairement la locale pour cet email
    I18n.with_locale(locale) do
      # La méthode avec super utilisera automatiquement le bon template
      # basé sur la locale courante (reset_password_instructions.fr.html.erb)
      super
    end
  end

  # Confirmation of the address (web UI only, see User#send_confirmation_notification?).
  def confirmation_instructions(record, token, opts = {})
    @confirmation_url = user_confirmation_url(confirmation_token: token, **WebOrigin.url_options)
    I18n.with_locale(mail_locale_for(record)) { super }
  end

  private

  def mail_locale_for(record)
    locale = record.locale.to_s
    I18n.available_locales.map(&:to_s).include?(locale) ? locale : I18n.default_locale
  end

  # Nouvelle UI Rails (NEW_UI) : page de réinitialisation servie par Rails,
  # sinon celle du frontend React. Le même token marche sur les deux.
  def reset_password_url_for(token)
    if NewUi.enabled?
      edit_user_password_url(reset_password_token: token, **WebOrigin.url_options)
    else
      "#{@frontend_url}/reset-password?reset_password_token=#{token}"
    end
  end
end
