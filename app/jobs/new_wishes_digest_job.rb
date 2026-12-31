# frozen_string_literal: true

# Récapitulatif quotidien « Nouveaux souhaits dans mes cercles » (GIF-16, config/recurring.yml).
# Idempotent : un seul récapitulatif par personne et par jour.
class NewWishesDigestJob < ApplicationJob
  queue_as :default

  def perform
    return unless NewUi.enabled?

    Notification::NewWishesDigest.deliver_all!
  end
end
