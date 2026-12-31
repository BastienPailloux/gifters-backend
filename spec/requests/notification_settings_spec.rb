# frozen_string_literal: true

require 'rails_helper'

# Profil, section « Rappels » (GIF-16) : les trois interrupteurs. Écran provisoire (GIF-25).
RSpec.describe 'Profil, section Rappels', type: :request do
  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  let!(:user) { create(:user, email: 'camille@example.com', password: 'secret123', locale: 'fr') }

  def sign_in_with_password
    post user_session_path, params: { user: { email: 'camille@example.com', password: 'secret123' } }
  end

  it 'requires a session' do
    get notification_settings_path

    expect(response).to redirect_to(new_user_session_path)
  end

  context 'when signed in' do
    before { sign_in_with_password }

    it 'shows the three switches with their state' do
      user.update!(notify_discussions: false)

      get notification_settings_path

      page = response.parsed_body
      expect(page.text).to include('Occasion dans 30 jours et 7 jours', 'Nouveaux souhaits dans mes cercles',
                                   'Messages sur les cadeaux que je suis')
      expect(page.at_css('input[type=checkbox][name="user[notify_occasion_reminders]"]')['checked']).to be_present
      expect(page.at_css('input[type=checkbox][name="user[notify_discussions]"]')['checked']).to be_nil
    end

    it 'saves the switches' do
      patch notification_settings_path, params: { user: { notify_occasion_reminders: '0', notify_new_wishes: '1',
                                                          notify_discussions: '1' } }

      expect(response).to redirect_to(notification_settings_path)
      expect(user.reload).to have_attributes(notify_occasion_reminders: false, notify_new_wishes: true,
                                             notify_discussions: true)
      follow_redirect!
      expect(response.body).to include('Rappels enregistrés')
    end

    it 'changes nothing else' do
      name = user.name
      patch notification_settings_path,
            params: { user: { notify_new_wishes: '0', name: 'Pirate', email: 'x@example.com' } }

      expect(user.reload).to have_attributes(name: name, email: 'camille@example.com', notify_new_wishes: false)
    end
  end
end
