# frozen_string_literal: true

# Link to the wish list of a person, shared with visitors without an account (GIF-14):
# create or regenerate it (the previous one stops working), disable it. For the signed in user
# or, with owner_id, for one of their managed profiles; 404 for anyone else.
class ListShareLinksController < ApplicationController
  before_action :authenticate_user!
  before_action :set_owner

  def create
    had_link = @owner.list_share_link.present?
    @owner.regenerate_list_share_link!(by: current_user)
    redirect_to dashboard_path, notice: had_link ? t('.regenerated') : t('.created')
  end

  def destroy
    @owner.revoke_list_share_links!
    redirect_to dashboard_path, notice: t('.revoked')
  end

  private

  # Freshly loaded: regenerating locks the row, which refuses a record with unsaved changes.
  def set_owner
    @owner = User.find(params.permit(:owner_id)[:owner_id].presence || current_user.id)
    raise ActiveRecord::RecordNotFound unless ListShareLink.manageable_by?(@owner, current_user)
  end
end
