# frozen_string_literal: true

# Public page of a wish list shared by link, for a visitor without an account (GIF-14), behind NEW_UI.
# Revoked or unknown token: 404 (still not indexable). The signed-in owner (or the parent of a
# managed owner) is sent to the dashboard: they cannot reserve their own wishes.
class PublicListsController < ApplicationController
  include CurrentGuest

  # Tokens are long but guessable by brute force: count unknown ones too (declared before set_link).
  rate_limit to: 60, within: 1.minute, name: 'public_list_lookups', with: -> { head :too_many_requests }
  before_action :no_index
  before_action :set_link

  layout 'auth'

  def show
    return render(:not_found, status: :not_found) unless @link
    return redirect_to(dashboard_path) if user_signed_in? && ListShareLink.manageable_by?(@link.owner, current_user)

    @owner = @link.owner
    @wishes = GiftIdea.on_public_list_of(@owner, reserved_by: current_guest).order(:created_at, :id)
  end

  private

  def no_index
    response.set_header('X-Robots-Tag', 'noindex, nofollow')
  end

  def set_link
    @link = ListShareLink.find_active(params[:token])
  end
end
