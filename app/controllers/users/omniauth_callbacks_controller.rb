# frozen_string_literal: true

module Users
  # Return of Google and Apple (OmniAuth). Signs in, creates the account or,
  # from the profile, links the provider to the signed in user.
  class OmniauthCallbacksController < Devise::OmniauthCallbacksController
    include RememberedByDefault

    # Apple returns with a cross-site POST (response_mode=form_post), without
    # CSRF token: the OmniAuth state checked by the strategy protects it.
    skip_forgery_protection only: :apple

    def google_oauth2
      authenticate_with_provider
    end

    def apple
      authenticate_with_provider
    end

    # Cancelled by the user, refused or broken flow (OmniAuth failure).
    def failure
      # Signed in: the user was linking a provider from the profile.
      redirect_to user_signed_in? ? connections_path : after_omniauth_failure_path_for(resource_name),
                  alert: t('users.omniauth_callbacks.failure', kind: provider_label(failed_strategy&.name))
    end

    private

    def authenticate_with_provider
      auth = request.env['omniauth.auth']
      result = OmniauthAuthenticator.new.call(auth: auth, current_user: current_user, locale: I18n.locale.to_s)
      kind = provider_label(auth.provider)

      if result.success?
        succeed(result.success, kind)
      else
        refuse(result.failure, kind)
      end
    end

    def succeed(value, kind)
      user = value[:user]
      if user_signed_in?
        redirect_to connections_path, notice: t("users.omniauth_callbacks.link.#{value[:outcome]}", kind: kind)
      else
        sign_in(user, event: :authentication)
        remember_signed_in(user)
        account_created! if value[:outcome] == :created
        redirect_to after_sign_in_path_for(user),
                    notice: t("users.omniauth_callbacks.sign_in.#{value[:outcome]}", kind: kind, name: user.name)
      end
    end

    def refuse(reason, kind)
      redirect_to(user_signed_in? ? connections_path : new_user_session_path,
                  alert: t("users.omniauth_callbacks.errors.#{reason}", kind: kind))
    end

    def provider_label(provider)
      t("users.providers.#{provider || 'unknown'}", default: provider.to_s.titleize)
    end
  end
end
