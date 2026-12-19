# frozen_string_literal: true

module Users
  # Sign in without password by a single use link sent by e-mail, valid 15
  # minutes. Following the link (GET) only shows a button: mail scanners
  # prefetch links, the token is consumed by the POST of that button.
  #
  # From the welcome page of an invitation (GIF-13), the request carries the
  # invitation code: the link joins the circle once used (even in another
  # browser), and an address without account gets a sign up link (the page
  # then asks the first name).
  class MagicLinksController < ApplicationController
    include RememberedByDefault

    layout 'auth'

    rate_limit to: 5, within: 15.minutes, only: :create, with: -> { redirect_after_request }

    def show
      @magic_link = MagicLinkToken.find_usable(params[:token])
      redirect_to_new_with_alert unless @magic_link
    end

    def new; end

    # Same answer, in the same time, whether the account exists or not.
    def create
      MagicLinkRequestJob.perform_later(*[params[:email].to_s, invitation_code].compact)
      redirect_after_request
    end

    def consume
      @magic_link = MagicLinkToken.find_usable(params[:token])
      return redirect_to_new_with_alert unless @magic_link
      return name_missing if name_missing?

      user = MagicLinkToken.consume(params[:token], name: params[:name], locale: I18n.locale.to_s)
      return redirect_to_new_with_alert unless user

      sign_in_with_link(user)
    end

    private

    def sign_in_with_link(user)
      remember_pending_invitation(@magic_link.invitation, since: Time.current) if @magic_link.invitation
      account_created! if user.previously_new_record? # sign up link: the account was created just now
      sign_in(user, event: :authentication)
      remember_signed_in(user)
      redirect_to after_sign_in_path_for(user), notice: signed_in_notice(user)
    end

    def signed_in_notice(user)
      user.password_discarded? ? t('users.magic_links.consume.password_discarded') : t('devise.sessions.signed_in')
    end

    # A sign up link creates the account with the first name typed on its page.
    def name_missing?
      @magic_link.account.nil? && params[:name].to_s.strip.empty?
    end

    def name_missing
      @name_error = t('users.magic_links.show.name_missing')
      render :show, status: :unprocessable_content
    end

    def invitation_code
      Invitation.normalize_code(params[:invitation]) if params[:invitation].present?
    end

    def redirect_after_request
      if invitation_code
        redirect_to short_invitation_path(invitation_code), notice: t('users.magic_links.create.sent_from_invitation')
      else
        redirect_to new_user_session_path, notice: t('users.magic_links.create.sent')
      end
    end

    def redirect_to_new_with_alert
      redirect_to new_magic_link_path, alert: t('users.magic_links.invalid')
    end
  end
end
