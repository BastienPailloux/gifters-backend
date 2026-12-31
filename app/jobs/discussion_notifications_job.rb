# frozen_string_literal: true

# Prévient les suiveurs d'un cadeau des messages de sa discussion (GIF-16), quelques minutes
# après un message (Notification::Discussion::DELAY). Un cadeau supprimé entre-temps : rien.
class DiscussionNotificationsJob < ApplicationJob
  queue_as :default
  discard_on ActiveJob::DeserializationError

  def perform(gift_idea)
    return unless NewUi.enabled?

    Notification::Discussion.deliver_all!(gift_idea)
  end
end
