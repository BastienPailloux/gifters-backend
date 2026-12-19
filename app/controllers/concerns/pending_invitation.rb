# frozen_string_literal: true

# Invitation opened before signing in or up (GIF-13): the welcome page /i/<code>
# remembers its code in the session, and whichever way the visitor then signs in
# (password, sign up, Google / Apple, magic link) they join the circle and land on it.
# Forgotten once used, and ignored if the link expired or was revoked meanwhile.
module PendingInvitation
  extend ActiveSupport::Concern

  SESSION_KEY = :pending_invitation_code

  private

  def remember_pending_invitation(invitation)
    session[SESSION_KEY] = invitation.code
  end

  # Path of the circle joined, or nil.
  def join_pending_invitation(user)
    code = session.delete(SESSION_KEY)
    invitation = Invitation.active.from_code(code) if code
    return unless invitation && user.is_a?(User)

    result = Invitations::InvitationAcceptanceService.new.call(invitation: invitation, user_ids: [user.id],
                                                               current_user: user)
    group_path(invitation.group) if result.success?
  end
end
