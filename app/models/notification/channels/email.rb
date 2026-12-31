# frozen_string_literal: true

class Notification
  module Channels
    # Canal e-mail : un message « Ruban » par notification, mis en forme par NotificationMailer
    # (une méthode par type) au moment de l'envoi. Un canal répond à `deliverable_to?(user)` et
    # `deliver(notification)` : le push (GIF-29) s'ajoutera à `Notification.channels`.
    module Email
      def self.deliverable_to?(user)
        user.email.present?
      end

      def self.deliver(notification)
        NotificationMailer.public_send(notification.kind, notification).deliver_later
      end
    end
  end
end
