# frozen_string_literal: true

module Users
  # Resolves the user behind a Google or Apple sign in (OmniAuth auth hash).
  #
  # Signed out:
  # - identity known: signs its user in (:signed_in);
  # - e-mail verified by the provider and used by a standard account whose
  #   address is confirmed: links the provider to it (:linked);
  # - e-mail unknown and verified: creates a standard account without
  #   password (:created); unknown but unverified: refused (:email_unverified),
  #   nobody can squat an address they do not own;
  # - e-mail used but not verified (or by an unconfirmed account, or by a
  #   managed profile): refused
  #   (:email_taken), the owner has to sign in first and link from the profile.
  #
  # Signed in (profile, "Connexion"): links the provider to current_user
  # whatever its e-mail, once current_user has confirmed its own address,
  # unless that provider account belongs to someone else.
  class OmniauthAuthenticator
    include Dry::Monads[:result]

    def call(auth:, current_user: nil, locale: I18n.default_locale.to_s)
      identity = Identity.find_by(provider: auth.provider.to_s, uid: auth.uid.to_s)

      if current_user
        link_to_current_user(current_user, identity, auth)
      elsif identity
        sign_in_with(identity)
      else
        sign_in_by_email(auth, locale)
      end
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
      # Two callbacks racing for the same provider account or e-mail.
      Failure(:linked_elsewhere)
    end

    private

    # Only once the address is confirmed: otherwise whoever created an account
    # with someone else's address could attach their own Google / Apple to it
    # before its owner confirms it (pre-hijacking).
    def link_to_current_user(user, identity, auth)
      return Success(user: user, outcome: :already_linked) if identity&.user_id == user.id
      return Failure(:unconfirmed) unless user.confirmed?
      return Failure(:linked_elsewhere) if identity
      return Failure(:provider_already_linked) if user.identities.exists?(provider: auth.provider.to_s)

      create_identity(user, auth)
      Success(user: user, outcome: :linked)
    end

    def sign_in_with(identity)
      return Failure(:inactive) unless identity.user.active_for_authentication?

      Success(user: identity.user, outcome: :signed_in)
    end

    def sign_in_by_email(auth, locale)
      email = auth.info&.email.to_s.strip.downcase.presence
      return Failure(:email_missing) unless email

      existing = User.find_by(email: email)
      return Failure(existing ? :email_taken : :email_unverified) unless verified_email?(auth)
      return create_account(auth, email, locale) unless existing

      link_by_email(existing, auth)
    end

    # Never confirmed: whoever created the account may not own the address
    # (pre-hijacking). Its owner signs in, then links from the profile.
    def link_by_email(existing, auth)
      return Failure(:email_taken) unless existing.standard? && existing.confirmed?

      create_identity(existing, auth)
      Success(user: existing, outcome: :linked)
    end

    def create_account(auth, email, locale)
      user = User.new_without_password(email: email, name: display_name(auth, email), account_type: 'standard',
                                       locale: locale)
      user.identities.build(identity_attributes(auth))
      user.skip_confirmation! # verified by the provider
      user.save!
      Success(user: user, outcome: :created)
    end

    def create_identity(user, auth)
      user.identities.create!(identity_attributes(auth))
    end

    def identity_attributes(auth)
      { provider: auth.provider.to_s, uid: auth.uid.to_s, email: auth.info&.email.presence }
    end

    # Google sends a boolean, Apple a boolean or the string "true".
    def verified_email?(auth)
      [true, 'true'].include?(auth.info&.email_verified)
    end

    def display_name(auth, email)
      # Raw keys: OmniAuth's InfoHash#name falls back on the e-mail.
      info = auth.info || {}
      info[:name].presence || [info[:first_name], info[:last_name]].compact_blank.join(' ').presence ||
        email.split('@').first
    end
  end
end
