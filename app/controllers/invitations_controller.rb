# frozen_string_literal: true

# Short invitation link gifters.fr/i/<code> (GIF-13), behind NEW_UI.
#
# - Visitor: welcome page (who invites, the circle, its members), then Apple / Google /
#   magic link / password; the code waits in the session (PendingInvitation) and the
#   visitor joins once signed in.
# - Signed in: join in one click. Member already: straight to the circle.
# - Expired or revoked: says so (410) and offers to ask the inviter for a new link.
# Unknown code: 404. The members are only shown while the link is active.
class InvitationsController < ApplicationController
  RENEWAL_INTERVAL = 1.day

  # Codes are short: slow down whoever would try them one after another. Declared before
  # set_invitation so that unknown codes (404) are counted too, on every action.
  rate_limit to: 30, within: 1.minute, name: 'lookups', with: -> { head :too_many_requests }
  rate_limit to: 10, within: 1.hour, only: :request_renewal, name: 'renewals', with: -> { head :too_many_requests }
  before_action :authenticate_user!, only: :accept
  before_action :set_invitation

  layout 'auth'

  def show
    return render(:expired, status: :gone) unless @invitation.active?
    return redirect_to(group_path(@group)) if user_signed_in? && @group.users.include?(current_user)

    remember_pending_invitation(@invitation) unless user_signed_in?
    @members = members_inviter_first
  end

  def accept
    return redirect_to(short_invitation_path(@invitation.code)) unless @invitation.active?

    result = join_circle
    if result.failure?
      redirect_to short_invitation_path(@invitation.code), alert: t('.failed')
    else
      redirect_to group_path(@group), notice: joined_notice(result.value!)
    end
  end

  # Same answer whether an e-mail leaves or not (at most one a day per link).
  def request_renewal
    InvitationMailer.renewal_requested(@invitation).deliver_later if !@invitation.active? && renewal_claimed?
    renewal_requested
  end

  private

  def set_invitation
    @invitation = Invitation.short_links.includes(:group, :created_by).from_code(params[:code])
    raise ActiveRecord::RecordNotFound unless @invitation

    @group = @invitation.group
  end

  def joined_notice(value)
    return t('invitations.accept.already_member', group: @group.name) if value[:already_member]

    t('invitations.accept.joined', group: @group.name)
  end

  def join_circle
    Invitations::InvitationAcceptanceService.new
                                            .call(invitation: @invitation, user_ids: [current_user.id],
                                                  current_user: current_user)
  end

  def members_inviter_first
    @group.users.order(:name).to_a.partition { |user| user == @invitation.created_by }.flatten
  end

  # Atomic: two requests at once send one e-mail.
  def renewal_claimed?
    Invitation.where(id: @invitation.id)
              .where('renewal_requested_at IS NULL OR renewal_requested_at < ?', RENEWAL_INTERVAL.ago)
              .update_all(renewal_requested_at: Time.current) == 1 # rubocop:disable Rails/SkipsModelValidations
  end

  def renewal_requested
    redirect_to short_invitation_path(@invitation.code),
                notice: t('invitations.request_renewal.requested', name: @invitation.renewal_contact.name)
  end
end
