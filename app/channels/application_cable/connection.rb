module ApplicationCable
  # WebSocket of the HTML UI (Turbo Streams): the user signed in by the Devise session cookie.
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      self.current_user = env['warden']&.user(:user) || reject_unauthorized_connection
    end
  end
end
