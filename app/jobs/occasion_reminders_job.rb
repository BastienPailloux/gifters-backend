# frozen_string_literal: true

# Rappels « Occasion dans 30 jours et 7 jours » (GIF-16), chaque jour (config/recurring.yml).
# Idempotent : relancé le même jour, il ne rappelle personne deux fois.
class OccasionRemindersJob < ApplicationJob
  queue_as :default

  def perform
    return unless NewUi.enabled?

    Occasion::Reminders.deliver_due!
  end
end
