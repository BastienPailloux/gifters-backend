# frozen_string_literal: true

module Users
  # Web "forgot password" flow. The reset email links here when NewUi is
  # enabled (see DeviseMailer), otherwise to the React app.
  class PasswordsController < Devise::PasswordsController
    include FrenchLocale
    include RememberedByDefault

    layout 'auth'

    def update
      super { |user| remember_signed_in(user) }
    end

    protected

    def after_sending_reset_password_instructions_path_for(_resource_name)
      new_user_session_path
    end
  end
end
