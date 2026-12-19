# frozen_string_literal: true

module Users
  # Profile, "Connexion" section: Google / Apple accounts linked to the user
  # (linked through the OmniAuth flow, unlinked here) and the password,
  # added for an account created by a provider, changed otherwise.
  # Placeholder screen until the profile (GIF-25).
  class ConnectionsController < ApplicationController
    include FrenchLocale
    include RememberedByDefault

    before_action :authenticate_user!

    def show
      @identities = current_user.identities.index_by(&:provider)
    end

    def unlink
      identity = current_user.identities.find(params.expect(:id))
      kind = t("users.providers.#{identity.provider}")

      if current_user.can_unlink?(identity)
        identity.destroy!
        redirect_to connections_path, notice: t('.unlinked', kind: kind), status: :see_other
      else
        redirect_to connections_path, alert: t('.refused'), status: :see_other
      end
    end

    def update_password
      if save_password
        bypass_sign_in(current_user)
        # The remember cookie is salted with the password: issue a new one.
        remember_signed_in(current_user)
        redirect_to connections_path, notice: t('.updated'), status: :see_other
      else
        @identities = current_user.identities.index_by(&:provider)
        render :show, status: :unprocessable_content
      end
    end

    private

    def password_params
      params.expect(user: %i[current_password password password_confirmation])
    end

    def save_password
      attributes = password_params
      if attributes[:password].blank?
        current_user.errors.add(:password, :blank)
        return false
      end
      return current_user.update_with_password(attributes) if current_user.password?

      current_user.update(attributes.except(:current_password))
    end
  end
end
