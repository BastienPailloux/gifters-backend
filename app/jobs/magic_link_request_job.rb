# frozen_string_literal: true

# Looks the account up and e-mails it a magic link. Done in a job so that
# POST /lien-magique answers in the same time whether the account exists or
# not (no e-mail enumeration by timing).
class MagicLinkRequestJob < ApplicationJob
  queue_as :default

  def perform(email)
    user = User.find_by(email: email.to_s.strip.downcase.presence)
    return unless user&.active_for_authentication?

    MagicLinkMailer.sign_in_link(user, MagicLinkToken.issue_for(user)).deliver_now
  end
end
