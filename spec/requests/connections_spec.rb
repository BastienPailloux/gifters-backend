# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Profile, "Connexion" section', type: :request do
  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  let!(:user) { create(:user, name: 'Camille', email: 'camille@example.com', password: 'secret123') }

  def sign_in_with_password(password = 'secret123')
    post user_session_path, params: { user: { email: 'camille@example.com', password: password } }
  end

  it 'requires a session' do
    get connections_path

    expect(response).to redirect_to(new_user_session_path)
  end

  describe 'GET /profil/connexion' do
    before { sign_in_with_password }

    it 'shows Google as linked and Apple as linkable' do
      create(:identity, user: user, provider: 'google_oauth2')

      get connections_path

      page = response.parsed_body
      google = page.at_css('[data-provider="google_oauth2"]')
      apple = page.at_css('[data-provider="apple"]')
      expect(google.text).to include('Google').and include('Lié').and include('Délier')
      expect(apple.text).to include('Apple').and include('Lier')
      expect(apple.at_css('form')['action']).to eq('/auth/apple')
      expect(response.body).to include('Modifier le mot de passe')
    end
  end

  context 'when the address of the account is not confirmed' do
    before do
      user.update!(confirmed_at: nil)
      sign_in_with_password
    end

    it 'offers to confirm it instead of linking a provider' do
      get connections_path

      page = response.parsed_body
      expect(page.at_css('[data-provider="google_oauth2"] form')).to be_nil
      expect(response.body).to include('Confirme ton adresse e-mail pour lier Google ou Apple')
      expect(page.at_css("form[action='/confirmation']")).to be_present
    end
  end

  describe 'DELETE /profil/connexion/fournisseurs/:id' do
    it 'unlinks a provider when a password remains' do
      identity = create(:identity, user: user)
      sign_in_with_password

      delete connections_identity_path(identity)

      expect(response).to redirect_to(connections_path)
      expect(flash[:notice]).to include('Google n’est plus lié')
      expect(user.identities).to be_empty
    end

    it 'refuses to unlink the only way to sign in' do
      identity = create(:identity, user: user)
      sign_in_with_password
      user.update!(password_set: false)

      delete connections_identity_path(identity)

      expect(response).to redirect_to(connections_path)
      expect(flash[:alert]).to include('Ajoute un mot de passe')
      expect(user.identities.count).to eq(1)
    end

    it 'cannot unlink the identity of someone else' do
      other_identity = create(:identity)
      sign_in_with_password

      delete connections_identity_path(other_identity)

      expect(response).to have_http_status(:not_found)
      expect(other_identity.reload).to be_present
    end
  end

  describe 'PATCH /profil/connexion/mot-de-passe' do
    before { sign_in_with_password }

    it 'changes the password with the current one and keeps the session' do
      patch connections_password_path, params: { user: { current_password: 'secret123', password: 'new-secret',
                                                         password_confirmation: 'new-secret' } }

      expect(response).to redirect_to(connections_path)
      expect(flash[:notice]).to eq('Ton mot de passe est enregistré.')
      expect(user.reload.valid_password?('new-secret')).to be(true)
      get dashboard_path
      expect(response).to have_http_status(:ok)
    end

    it 'refuses a wrong current password' do
      patch connections_password_path, params: { user: { current_password: 'nope', password: 'new-secret',
                                                         password_confirmation: 'new-secret' } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(user.reload.valid_password?('secret123')).to be(true)
    end

    it 'refuses a confirmation that does not match' do
      patch connections_password_path, params: { user: { current_password: 'secret123', password: 'new-secret',
                                                         password_confirmation: 'other' } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(user.reload.valid_password?('secret123')).to be(true)
    end

    it 'adds a first password without asking a current one to an account created by a provider' do
      user.update!(password_set: false)

      get connections_path
      expect(response.body).to include('Ajouter un mot de passe')
      expect(response.body).not_to include('Mot de passe actuel')

      patch connections_password_path, params: { user: { password: 'first-pass', password_confirmation: 'first-pass' } }

      expect(response).to redirect_to(connections_path)
      expect(user.reload).to have_attributes(password?: true)
      expect(user.valid_password?('first-pass')).to be(true)
    end
  end
end
