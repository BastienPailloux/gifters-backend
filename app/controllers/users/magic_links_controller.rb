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

    # Same answer, in the same time, whether the account exists or not.
    def create
      MagicLinkRequestJob.perform_later(params[:email].to_s)
      redirect_to new_user_session_path, notice: t('.sent')
    end

    def consume
      user = MagicLinkToken.consume(params[:token])
      return redirect_to_new_with_alert unless user

      sign_in(user, event: :authentication)
      remember_signed_in(user)
      notice = user.password_discarded? ? t('.password_discarded') : t('devise.sessions.signed_in')
      redirect_to stored_location_for(:user) || dashboard_path, notice: notice
    end

    private

    def redirect_to_new_with_alert
      redirect_to new_magic_link_path, alert: t('users.magic_links.invalid')
    end
  end
end
