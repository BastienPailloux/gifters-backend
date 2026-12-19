# frozen_string_literal: true

# Invitation opened before signing in or up (GIF-13): the welcome page /i/<code>
# remembers its code in the session (or the sign up link carries it).
#
# An account created since then joins the circle and lands on it ("après inscription,
# adhésion automatique"). An existing account is only brought back to the welcome page,
# where it joins with one click: anyone can ask a magic link for someone else's address
# with their own code, or link to /i/<code> from another site, and joining a circle
# shares one's wish list with it, so it needs the owner's click.
# Forgotten once used, and ignored if the link expired or was revoked meanwhile.
module PendingInvitation
  extend ActiveSupport::Concern

  SESSION_KEY = :pending_invitation

  private

  def remember_pending_invitation(invitation, since: Time.current)
    session[SESSION_KEY] = { 'code' => invitation.code, 'since' => since.to_f }
  end

  # Path of the circle joined, of the welcome page to confirm, or nil.
  def join_pending_invitation(user)
    pending = session.delete(SESSION_KEY)
    invitation = Invitation.active.from_code(pending['code']) if pending.is_a?(Hash)
    return unless invitation && user.is_a?(User)
    return short_invitation_path(invitation.code) unless created_since?(user, pending['since'])

    group_path(invitation.group) if joined?(invitation, user)
  end

  def created_since?(user, since)
    user.created_at.to_f >= since.to_f
  end

  def joined?(invitation, user)
    Invitations::InvitationAcceptanceService.new
                                            .call(invitation: invitation, user_ids: [user.id], current_user: user)
                                            .success?
  end
end
