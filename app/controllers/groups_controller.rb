# frozen_string_literal: true

# Circle page, behind NEW_UI. Placeholder until the circle screen (GIF-23): members, and
# for the admins the invitation link with its QR code (Ruban::InvitationLinkComponent).
# Where an invitation lands once accepted (GIF-13). 404 outside the circle.
class GroupsController < ApplicationController
  before_action :authenticate_user!

  def show
    @group = Group.find(params.expect(:id))
    raise ActiveRecord::RecordNotFound unless GroupPolicy.new(current_user, @group).show?

    @memberships = @group.memberships.includes(user: :parent).references(:users).order('users.name')
    @can_invite = GroupPolicy.new(current_user, @group).manage_invitations?
    @invitation_link = @group.invitation_link if @can_invite
  end
end
