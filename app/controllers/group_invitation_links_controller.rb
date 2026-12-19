# frozen_string_literal: true

# Invitation link of a circle (GIF-13), for its admins: regenerate it (the previous one
# stops working), disable it, or e-mail it (InvitationMailer). 404 for anyone else.
class GroupInvitationLinksController < ApplicationController
  before_action :authenticate_user!
  before_action :set_group
  # Per person: every e-mail goes to an address typed by hand.
  rate_limit to: 20, within: 1.hour, only: :email, by: -> { current_user.id },
             with: -> { redirect_to group_path(@group), alert: t('group_invitation_links.email.too_many') }

  def create
    @group.regenerate_invitation_link!(by: current_user)
    redirect_to group_path(@group), notice: t('.regenerated')
  end

  def destroy
    @group.revoke_invitation_links!
    redirect_to group_path(@group), notice: t('.revoked')
  end

  def email
    address = params[:email].to_s.strip
    return redirect_to(group_path(@group), alert: t('.invalid')) unless address.match?(URI::MailTo::EMAIL_REGEXP)

    InvitationMailer.invitation_created(current_link, address, sender: current_user).deliver_later
    redirect_to group_path(@group), notice: t('.sent', email: address)
  end

  private

  # The active link, or a new one when it expired or was disabled.
  def current_link
    @group.invitation_link || @group.regenerate_invitation_link!(by: current_user)
  end

  def set_group
    @group = Group.find(params.expect(:group_id))
    raise ActiveRecord::RecordNotFound unless GroupPolicy.new(current_user, @group).manage_invitations?
  end
end
