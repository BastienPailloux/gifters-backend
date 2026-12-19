# frozen_string_literal: true

# Deletes the magic link tokens expired for more than a day (used or not):
# they can no longer sign anyone in. Scheduled in config/recurring.yml.
class MagicLinkTokensCleanupJob < ApplicationJob
  queue_as :default

  def perform
    MagicLinkToken.where(expires_at: ...1.day.ago).delete_all
  end
end
