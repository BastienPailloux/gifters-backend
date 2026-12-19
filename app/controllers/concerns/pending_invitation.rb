# frozen_string_literal: true

# Invitation opened before signing in or up (GIF-13): the welcome page /i/<code>
# remembers its code in the session for an hour (or the sign up link carries it).
#
# An account that the sign in flow itself just created (sign up, account created
# through Google / Apple, sign up link: `account_created!`) joins the circle and lands
# on it ("après inscription, adhésion automatique"). Any other account is only brought
# back to the welcome page, where it joins with one click: anyone can ask a magic link
# for someone else's address with their own code, or link to /i/<code> from another
# site, and joining a circle shares one's wish list with it, so it needs the owner's click.
# Forgotten once used, and ignored if the link expired or was revoked meanwhile.
module PendingInvitation
  extend ActiveSupport::Concern

  SESSION_KEY = :pending_invitation
  VALIDITY = 1.hour

  private

  def remember_pending_invitation(invitation, since: Time.current)
    session[SESSION_KEY] = { 'code' => invitation.code, 'since' => since.to_f }
  end

  # Called by the code path that created the account of this request.
  def account_created!
    @account_created = true
  end

  # Path of the circle joined, of the welcome page to confirm, or nil.
  def join_pending_invitation(user)
    invitation = pending_invitation
    return unless invitation && user.is_a?(User)
    return short_invitation_path(invitation.code) unless @account_created

    group_path(invitation.group) if joined?(invitation, user)
  end

  def pending_invitation
    pending = session.delete(SESSION_KEY)
    return unless pending.is_a?(Hash) && pending['since'].to_f > VALIDITY.ago.to_f

    Invitation.short_links.active.from_code(pending['code'])
  end

  def joined?(invitation, user)
    Invitations::InvitationAcceptanceService.new
                                            .call(invitation: invitation, user_ids: [user.id], current_user: user)
                                            .success?
  end
end
