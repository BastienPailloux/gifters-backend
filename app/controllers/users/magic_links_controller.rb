# frozen_string_literal: true

module Users
  # Sign in without password by a single use link sent by e-mail, valid 15
  # minutes. Following the link (GET) only shows a button: mail scanners
  # prefetch links, the token is consumed by the POST of that button.
  class MagicLinksController < ApplicationController
    include FrenchLocale
    include RememberedByDefault

    layout 'auth'

    rate_limit to: 5, within: 15.minutes, only: :create,
               with: -> { redirect_to new_user_session_path, notice: t('users.magic_links.create.sent') }

    def show
      @magic_link = MagicLinkToken.find_usable(params[:token])
      redirect_to_new_with_alert unless @magic_link
    end

    def new; end

    # Same answer whether the account exists or not (no e-mail enumeration).
    def create
      user = User.find_by(email: params[:email].to_s.strip.downcase.presence)
      if user&.active_for_authentication?
        MagicLinkMailer.sign_in_link(user, MagicLinkToken.issue_for(user)).deliver_later
      end

      redirect_to new_user_session_path, notice: t('.sent')
    end

    def consume
      user = MagicLinkToken.consume(params[:token])
      return redirect_to_new_with_alert unless user

      sign_in(user, event: :authentication)
      remember_signed_in(user)
      redirect_to stored_location_for(:user) || dashboard_path, notice: t('devise.sessions.signed_in')
    end

    private

    def redirect_to_new_with_alert
      redirect_to new_magic_link_path, alert: t('users.magic_links.invalid')
    end
  end
end
