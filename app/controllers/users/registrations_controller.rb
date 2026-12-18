# frozen_string_literal: true

module Users
  # Web sign up: creates a standard account and signs it in (remembered).
  class RegistrationsController < Devise::RegistrationsController
    include FrenchLocale
    include RememberedByDefault

    layout 'auth'

    before_action :configure_sign_up_params, only: :create

    def create
      super { |user| remember_signed_in(user) }
    end

    protected

    def configure_sign_up_params
      devise_parameter_sanitizer.permit(:sign_up, keys: [:name])
    end

    def build_resource(hash = {})
      super(hash.merge(account_type: 'standard', locale: I18n.locale.to_s))
    end
  end
end
