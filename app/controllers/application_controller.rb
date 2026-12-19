# frozen_string_literal: true

# Base controller for the HTML (Hotwire) part of the app: session, cookies,
# flash and CSRF protection. The JSON API under /api/v1 inherits from
# Api::V1::BaseController (ActionController::API, stateless JWT) instead.
class ApplicationController < ActionController::Base
  include Localization
  include PendingInvitation

  protect_from_forgery with: :exception

  protected

  # The circle of a pending invitation (PendingInvitation), else back to the page
  # that required a session, stored by Devise when authenticate_user! redirected
  # to the sign in page (read in any case: it is forgotten once read).
  def after_sign_in_path_for(resource_or_scope)
    stored_location = stored_location_for(resource_or_scope)
    join_pending_invitation(resource_or_scope) || stored_location || dashboard_path
  end

  def after_sign_out_path_for(_resource_or_scope)
    new_user_session_path
  end
end
