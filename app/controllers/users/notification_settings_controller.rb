# frozen_string_literal: true

module Users
  # Profil, section « Rappels » (GIF-16) : les trois interrupteurs des e-mails de rappel et de
  # notification (Notification::PREFERENCES). Écran provisoire en attendant le profil (GIF-25).
  class NotificationSettingsController < ApplicationController
    before_action :authenticate_user!

    def show; end

    def update
      if current_user.update(settings_params)
        redirect_to notification_settings_path, notice: t('.updated'), status: :see_other
      else
        redirect_to notification_settings_path, alert: t('.failed'), status: :see_other
      end
    end

    private

    def settings_params
      params.expect(user: Notification::PREFERENCES.values)
    end
  end
end
