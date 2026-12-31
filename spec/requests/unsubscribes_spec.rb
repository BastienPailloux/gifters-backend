# frozen_string_literal: true

require 'rails_helper'

# Désinscription en un clic d'un type d'e-mail (GIF-16), sans session : jeton signé du lien.
RSpec.describe 'Désinscription', type: :request do
  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  let(:user) { create(:user, locale: 'fr') }
  let(:token) { user.unsubscribe_token }

  describe 'GET /desinscription' do
    it 'asks for a confirmation, without changing anything (mail scanners open links)' do
      get unsubscribe_path(token: token, type: 'new_wishes')

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Nouveaux souhaits dans mes cercles')
      expect(response.parsed_body.at_css("form[action='#{unsubscribe_path}'][method='post']")).to be_present
      expect(user.reload.notify_new_wishes).to be(true)
      expect(response.headers['X-Robots-Tag']).to eq('noindex, nofollow')
    end

    it 'refuses an invalid link' do
      get unsubscribe_path(token: 'forged', type: 'new_wishes')

      expect(response).to have_http_status(:not_found)
      expect(response.body).to include('Ce lien n’est plus valide')
    end

    it 'refuses an unknown type' do
      get unsubscribe_path(token: token, type: 'newsletter_subscription')

      expect(response).to have_http_status(:not_found)
    end

    it 'refuses the link once the address changed' do
      token
      user.update!(email: 'autre@example.com')

      get unsubscribe_path(token: token, type: 'new_wishes')

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'POST /desinscription' do
    it 'turns the switch off, from the button of the page' do
      post unsubscribe_path, params: { token: token, type: 'discussion' }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('C’est fait')
      expect(user.reload.notify_discussions).to be(false)
      expect(user.notify_new_wishes).to be(true)
    end

    it 'accepts the one click POST of a mail client (RFC 8058), without a CSRF token' do
      ActionController::Base.allow_forgery_protection = true
      post unsubscribe_path(token: token, type: 'occasion_reminder'), params: { 'List-Unsubscribe' => 'One-Click' }

      expect(response).to have_http_status(:ok)
      expect(user.reload.notify_occasion_reminders).to be(false)
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    it 'works for an account that no longer passes a later validation' do
      user.update_column(:name, '') # rubocop:disable Rails/SkipsModelValidations

      post unsubscribe_path, params: { token: token, type: 'discussion' }

      expect(response).to have_http_status(:ok)
      expect(user.reload.notify_discussions).to be(false)
    end

    it 'refuses an invalid link' do
      post unsubscribe_path, params: { token: 'forged', type: 'discussion' }

      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'rate limit' do
    before { allow(UnsubscribesController.cache_store).to receive(:increment).and_return(1000) }

    it 'throttles the page past the limit' do
      get unsubscribe_path(token: token, type: 'new_wishes')

      expect(response).to have_http_status(:too_many_requests)
    end

    it 'never throttles the one click POST (mail providers send many from few IPs)' do
      post unsubscribe_path, params: { token: token, type: 'discussion' }

      expect(response).to have_http_status(:ok)
    end
  end
end
