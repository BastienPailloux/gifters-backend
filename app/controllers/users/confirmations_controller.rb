# frozen_string_literal: true

module Users
  # E-mail confirmation (Devise :confirmable) of the web UI. A confirmed
  # address lets Google / Apple be linked automatically to the account.
  class ConfirmationsController < Devise::ConfirmationsController
    include FrenchLocale

    layout 'auth'

    # Same answer whether the account exists or not (no e-mail enumeration).
    def create
      email = params.fetch(:user, {}).permit(:email)[:email]
      resource_class.send_confirmation_instructions(email: email) if email.present?
      redirect_to new_user_session_path, notice: t('devise.confirmations.send_paranoid_instructions')
    end

    protected

    def after_confirmation_path_for(_resource_name, _resource)
      signed_in?(resource_name) ? dashboard_path : new_user_session_path
    end
  end
end
