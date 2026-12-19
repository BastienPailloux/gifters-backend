# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Web authentication (session)', type: :request do
  let!(:user) { create(:user, name: 'Camille', email: 'camille@example.com', password: 'secret123') }

  def sign_in_via_form(email: 'camille@example.com', password: 'secret123')
    post user_session_path, params: { user: { email: email, password: password } }
  end

  context 'when NEW_UI is disabled' do
    before { allow(NewUi).to receive(:enabled?).and_return(false) }

    it 'does not expose the HTML sign in page' do
      get '/connexion'

      expect(response).to have_http_status(:not_found)
    end
  end

  context 'when NEW_UI is enabled' do
    before { allow(NewUi).to receive(:enabled?).and_return(true) }

    it 'serves the sign in page' do
      get new_user_session_path

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq('text/html')
    end

    it 'redirects to the dashboard after signing in, without issuing a JWT' do
      sign_in_via_form

      expect(response).to redirect_to(dashboard_path)
      expect(response).to have_http_status(:see_other)
      expect(response.headers['Authorization']).to be_nil
    end

    it 'sets a persistent remember cookie by default' do
      sign_in_via_form

      set_cookies = Array(response.headers['Set-Cookie']).flat_map { |header| header.split("\n") }
      remember = set_cookies.find { |c| c.start_with?('remember_user_token=') }
      expect(remember).to be_present
      expect(remember).to match(/httponly/i)
      expect(remember).to match(/expires=/i)
    end

    it 'answers 422 with the form when the password is wrong (Turbo renders it)' do
      sign_in_via_form(password: 'nope')

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include('Adresse e-mail ou mot de passe incorrect.')
    end

    it 'signs in a user created through the React signup with the same password' do
      post '/api/v1/signup', params: { user: { name: 'Alix', email: 'alix@example.com', password: 'react-pass',
                                               password_confirmation: 'react-pass' } }
      expect(response).to have_http_status(:ok)

      sign_in_via_form(email: 'alix@example.com', password: 'react-pass')

      expect(response).to redirect_to(dashboard_path)
    end

    it 'keeps the API stateless: the web session does not authenticate /api/v1' do
      sign_in_via_form
      get dashboard_path
      expect(response).to have_http_status(:ok)

      get '/api/v1/users', headers: { 'Accept' => 'application/json' }

      expect(response).to have_http_status(:unauthorized)
    end

    it 'keeps the JWT login of the API working' do
      post '/api/v1/login', params: { user: { email: 'camille@example.com', password: 'secret123' } }

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.dig('data', 'token')).to be_present
    end

    it 'requires a session for the dashboard and remembers the requested URL' do
      get dashboard_path(depuis: 'invitation')

      expect(response).to redirect_to(new_user_session_path)

      sign_in_via_form
      expect(response).to redirect_to(dashboard_path(depuis: 'invitation'))
    end

    it 'restores the session from the remember cookie alone (native app relaunch)' do
      sign_in_via_form
      remember = cookies['remember_user_token']
      expect(remember).to be_present

      reset!
      cookies['remember_user_token'] = remember
      get dashboard_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Bonjour Camille')
    end

    it 'signs out with DELETE and redirects to the sign in page' do
      sign_in_via_form

      delete destroy_user_session_path

      expect(response).to redirect_to(new_user_session_path)
      get dashboard_path
      expect(response).to redirect_to(new_user_session_path)
    end

    it 'closes the WebSockets of the user when signing out (live discussions, GIF-11)' do
      connections = instance_double(ActionCable::RemoteConnections::RemoteConnection, disconnect: nil)
      remote = instance_double(ActionCable::RemoteConnections)
      allow(ActionCable.server).to receive(:remote_connections).and_return(remote)
      allow(remote).to receive(:where).with(current_user: user).and_return(connections)
      sign_in_via_form

      delete destroy_user_session_path

      expect(connections).to have_received(:disconnect)
    end
  end
end
