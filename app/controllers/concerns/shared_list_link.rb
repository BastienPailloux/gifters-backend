# frozen_string_literal: true

# Common behavior of the controllers serving a wish list shared by link (GIF-14):
# not indexable, throttled lookups (unknown tokens included), the active link in @link
# (nil when revoked or unknown) and who acts: the signed-in member, else the guest.
module SharedListLink
  extend ActiveSupport::Concern

  included do
    include CurrentGuest

    # Tokens are long but guessable by brute force: count unknown ones too (declared before set_link).
    rate_limit to: 60, within: 1.minute, name: 'public_list_lookups', with: -> { head :too_many_requests }
    before_action :no_index
    helper_method :current_guest

    layout 'auth'
  end

  private

  def no_index
    response.set_header('X-Robots-Tag', 'noindex, nofollow')
  end

  def set_link
    @link = ListShareLink.find_active(params[:token])
  end

  def render_not_found
    render 'public_lists/not_found', status: :not_found
  end

  # The signed-in owner (or the parent of a managed owner) cannot reserve their own wishes.
  def owner_signed_in?
    user_signed_in? && ListShareLink.manageable_by?(@link.owner, current_user)
  end

  # A signed-in member acts in their own name; the guest cookie is ignored then.
  def acting_user
    user_signed_in? ? current_user : current_guest
  end
end
