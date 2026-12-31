# frozen_string_literal: true

# Rappels et notifications d'une personne (GIF-16) : ses trois interrupteurs (colonnes
# `notify_*`, voir Notification::PREFERENCES), le journal de ce qui lui a été envoyé et le jeton
# des liens de désinscription en un clic, sans expiration mais lié à l'adresse : un changement
# d'e-mail invalide les liens des anciens messages.
module NotificationPreferences
  extend ActiveSupport::Concern

  included do
    has_many :notifications, dependent: :delete_all

    # Empreinte de l'adresse (le jeton est signé, pas chiffré : l'adresse n'apparaît pas dans l'URL).
    generates_token_for(:unsubscribe) { Digest::SHA256.hexdigest(email.to_s).first(16) }
  end

  def unsubscribe_token
    generate_token_for(:unsubscribe)
  end
end
