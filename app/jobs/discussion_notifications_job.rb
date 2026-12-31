# frozen_string_literal: true

# Prévient les suiveurs d'un cadeau des messages de sa discussion (GIF-16), quelques minutes
# après un message (Notification::Discussion::DELAY). Un cadeau supprimé entre-temps : rien.
class DiscussionNotificationsJob < ApplicationJob
  queue_as :default
  discard_on ActiveJob::DeserializationError
  # Un seul à la fois par cadeau : deux jobs concurrents liraient la même dernière notification et
  # annonceraient deux fois les mêmes messages.
  limits_concurrency to: 1, key: ->(gift_idea) { gift_idea }, duration: 5.minutes

  def perform(gift_idea)
    return unless NewUi.enabled?

    Notification::Discussion.deliver_all!(gift_idea)
  end
end
