# frozen_string_literal: true

# Reserve ("Je m'en occupe") and cancel a wish from a shared list, without an account (GIF-14).
# The wish is always looked up inside the public list of the link owner: anything else is a 404.
class GuestReservationsController < ApplicationController
  include SharedListLink

  rate_limit to: 10, within: 1.hour, only: :create, name: 'guest_reservations',
             with: -> { head :too_many_requests }
  before_action :set_link
  before_action :require_link
  before_action :reject_owner

  def create
    wish = reservable_wish
    buyer = signed_in_or_new_guest
    return redirect_back_to_list(alert: t('list_shares.name_required')) unless buyer

    wish.reserve!(buyer) unless reserved_by?(wish, buyer)
    redirect_back_to_list(notice: t('list_shares.reserved'))
  rescue GiftIdea::Reservation::InvalidTransition
    redirect_back_to_list(alert: t('list_shares.already_reserved'))
  rescue ActiveRecord::RecordInvalid => e
    redirect_back_to_list(alert: invalid_guest_alert(e.record))
  end

  def destroy
    raise ActiveRecord::RecordNotFound unless acting_user

    wish = GiftIdea.on_public_list_of(@link.owner, reserved_by: acting_user).find(params.expect(:gift_idea_id))
    wish.cancel_reservation!
    redirect_back_to_list(notice: t('list_shares.cancelled'))
  rescue GiftIdea::Reservation::InvalidTransition
    redirect_back_to_list(alert: t('list_shares.cancel_failed'))
  end

  private

  def reservable_wish
    GiftIdea.on_public_list_of(@link.owner, any_reservation: true).find(params.expect(:gift_idea_id))
  end

  def reserved_by?(wish, buyer)
    wish.status == 'reserved' && wish.buyer_id == buyer.id
  end

  def require_link
    render_not_found unless @link
  end

  def reject_owner
    redirect_to(dashboard_path) if owner_signed_in?
  end

  # The signed-in member, else the guest of the cookie or a new one; nil when the name is missing.
  def signed_in_or_new_guest
    return current_user if user_signed_in?
    return if params[:name].to_s.strip.blank? && current_guest.nil?

    find_or_create_guest!(name: params[:name], contact_email: params[:email])
  end

  def invalid_guest_alert(guest)
    return t('list_shares.email_invalid') if guest.errors.include?(:contact_email)
    return t('list_shares.name_too_long') if guest.errors.of_kind?(:name, :too_long)

    t('list_shares.name_required')
  end

  def redirect_back_to_list(**flash)
    redirect_to public_list_path(@link.token), **flash
  end

  rescue_from ActiveRecord::RecordNotFound do
    render_not_found
  end
end
