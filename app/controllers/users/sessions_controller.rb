# frozen_string_literal: true

module Users
  # Web sign in / sign out (session cookie, Devise scope :user).
  class SessionsController < Devise::SessionsController
    include RememberedByDefault

    layout 'auth'

    def create
      super { |user| remember_signed_in(user) }
    end

    # Signing out also closes the user's WebSockets: open tabs stop receiving the live
    # discussions (DiscussionChannel).
    def destroy
      user = warden.user(:user) # not current_user: no Warden strategies on Devise screens
      super { ActionCable.server.remote_connections.where(current_user: user).disconnect if user }
    end
  end
end
