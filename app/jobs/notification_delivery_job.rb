# frozen_string_literal: true

# Envoi des e-mails de NotificationMailer (GIF-16) : une notification supprimée avant l'envoi (avec
# son occasion, son cadeau ou sa personne) n'a plus rien à dire.
class NotificationDeliveryJob < ActionMailer::MailDeliveryJob
  discard_on ActiveJob::DeserializationError
end
