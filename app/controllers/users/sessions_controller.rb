# frozen_string_literal: true

module Users
  # Web sign in / sign out (session cookie, Devise scope :user).
  class SessionsController < Devise::SessionsController
    include FrenchLocale
    include RememberedByDefault

    layout 'auth'

    def create
      super { |user| remember_signed_in(user) }
    end
  end
end
