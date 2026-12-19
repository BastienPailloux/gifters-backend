# frozen_string_literal: true

FactoryBot.define do
  factory :magic_link_token do
    user
    token_digest { MagicLinkToken.digest(SecureRandom.urlsafe_base64(32)) }
    expires_at { 15.minutes.from_now }
  end
end
