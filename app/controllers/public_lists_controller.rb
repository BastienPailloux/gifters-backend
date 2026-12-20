# frozen_string_literal: true

# Public page of a wish list shared by link, for a visitor without an account (GIF-14), behind NEW_UI.
# Revoked or unknown token: 404 (still not indexable). The signed-in owner (or the parent of a
# managed owner) is sent to the dashboard: they cannot reserve their own wishes.
class PublicListsController < ApplicationController
  include SharedListLink

  before_action :set_link

  def show
    return render_not_found unless @link
    return redirect_to(dashboard_path) if owner_signed_in?

    @owner = @link.owner
    @wishes = GiftIdea.on_public_list_of(@owner, reserved_by: acting_user).order(:created_at, :id)
  end
end
