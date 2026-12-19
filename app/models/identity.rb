# frozen_string_literal: true

# An account of a social sign in provider linked to a user: one per provider
# and per user, and one provider account (uid) belongs to a single user.
class Identity < ApplicationRecord
  PROVIDERS = %w[google_oauth2 apple].freeze

  belongs_to :user

  validates :provider, inclusion: { in: PROVIDERS }
  validates :uid, presence: true, uniqueness: { scope: :provider }
  validates :provider, uniqueness: { scope: :user_id }
end
