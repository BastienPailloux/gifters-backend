# frozen_string_literal: true

# Looks the account up and e-mails it a magic link. Done in a job so that
# POST /lien-magique answers in the same time whether the account exists or
# not (no e-mail enumeration by timing).
#
# From an invitation page (GIF-13), the link carries the invitation, and an
# address without account gets a sign up link while the invitation is active.
class MagicLinkRequestJob < ApplicationJob
  queue_as :default

  def perform(email, invitation_code = nil)
    email = MagicLinkToken.normalize_email(email)
    return unless email&.match?(URI::MailTo::EMAIL_REGEXP)

    invitation = Invitation.short_links.active.from_code(invitation_code) if invitation_code
    user = User.find_by(email: email)

    if user
      return unless user.active_for_authentication?

      MagicLinkMailer.sign_in_link(user, MagicLinkToken.issue_for(user, invitation: invitation)).deliver_now
    elsif invitation
      MagicLinkMailer.sign_up_link(email, MagicLinkToken.issue_for_sign_up(email, invitation: invitation),
                                   invitation).deliver_now
    end
  end
end
