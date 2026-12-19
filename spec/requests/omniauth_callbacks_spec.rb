# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Sign in with Google or Apple (OmniAuth callbacks)', type: :request do
  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  # Starts the flow like the button (POST, OmniAuth 2) and follows the mocked
  # provider back to the callback.
  def continue_with(provider)
    post "/auth/#{provider}"
    expect(response).to redirect_to(%r{/auth/#{provider}/callback})
    follow_redirect!
  end

  def signed_in?
    get dashboard_path
    response.ok?
  end

  %i[google_oauth2 apple].each do |provider|
    describe provider.to_s do
      context 'with an identity already linked' do
        let!(:user) { create(:user, email: 'camille@example.com') }

        before { create(:identity, user: user, provider: provider.to_s, uid: 'abc') }

        it 'signs the user in, remembered, and redirects to the dashboard' do
          mock_omniauth(provider, uid: 'abc', email: 'other-address@example.com')

          continue_with(provider)

          expect(response).to redirect_to(dashboard_path)
          expect(cookies['remember_user_token']).to be_present
          expect(signed_in?).to be(true)
        end
      end

      context 'with a verified e-mail matching an existing account' do
        let!(:user) { create(:user, email: 'camille@example.com') }

        it 'links the provider to the account and signs in' do
          mock_omniauth(provider, uid: 'new-uid', email: 'Camille@Example.com')

          expect { continue_with(provider) }.not_to change(User, :count)

          expect(response).to redirect_to(dashboard_path)
          expect(user.identities.pluck(:provider, :uid)).to eq([[provider.to_s, 'new-uid']])
          expect(signed_in?).to be(true)
        end
      end

      context 'with a verified e-mail matching an account never confirmed' do
        let!(:squatter) { create(:user, :unconfirmed, email: 'camille@example.com', password: 'attacker') }

        it 'refuses to link it: whoever created it may not own the address' do
          mock_omniauth(provider, uid: 'new-uid', email: 'camille@example.com')

          expect { continue_with(provider) }.not_to change(Identity, :count)

          expect(response).to redirect_to(new_user_session_path)
          expect(flash[:alert]).to include('Un compte existe déjà avec cette adresse e-mail')
          expect(signed_in?).to be(false)
        end
      end

      context 'with an unverified e-mail already used by an account' do
        let!(:user) { create(:user, email: 'camille@example.com') }

        it 'refuses, does not link, and asks to sign in first' do
          mock_omniauth(provider, uid: 'new-uid', email: 'camille@example.com', email_verified: false)

          expect { continue_with(provider) }.not_to change(Identity, :count)

          expect(response).to redirect_to(new_user_session_path)
          follow_redirect!
          expect(response.body).to include('Un compte existe déjà avec cette adresse e-mail')
          expect(signed_in?).to be(false)
        end
      end

      context 'with an e-mail used by a managed profile' do
        before { create(:managed_user, email: 'camille@example.com') }

        it 'refuses without creating an account' do
          mock_omniauth(provider, uid: 'new-uid', email: 'camille@example.com')

          expect { continue_with(provider) }.not_to change(User, :count)

          expect(response).to redirect_to(new_user_session_path)
          expect(flash[:alert]).to include('Un compte existe déjà avec cette adresse e-mail')
        end
      end

      context 'with an unknown e-mail' do
        it 'creates a standard account without password, linked, and signs in' do
          mock_omniauth(provider, uid: 'new-uid', email: 'alix@example.com', name: 'Alix Durand')

          expect { continue_with(provider) }.to change(User, :count).by(1)

          user = User.find_by(email: 'alix@example.com')
          expect(user).to have_attributes(name: 'Alix Durand', account_type: 'standard', locale: 'fr')
          expect(user.password?).to be(false)
          expect(user.identities.pluck(:provider, :uid)).to eq([[provider.to_s, 'new-uid']])
          expect(response).to redirect_to(dashboard_path)
          expect(signed_in?).to be(true)
        end

        it 'falls back on the e-mail for the name when the provider gives none' do
          mock_omniauth(provider, uid: 'new-uid', email: 'alix@example.com', name: nil, first_name: nil,
                                  last_name: nil)

          continue_with(provider)

          expect(User.find_by(email: 'alix@example.com').name).to eq('alix')
        end
      end

      context 'with an unknown but unverified e-mail' do
        it 'refuses to create an account (nobody can squat an address)' do
          mock_omniauth(provider, uid: 'new-uid', email: 'alix@example.com', email_verified: false)

          expect { continue_with(provider) }.not_to change(User, :count)

          expect(response).to redirect_to(new_user_session_path)
          expect(flash[:alert]).to include('n’a pas pu confirmer ton adresse e-mail')
        end
      end

      context 'without any e-mail from the provider' do
        it 'refuses to create an account' do
          mock_omniauth(provider, uid: 'new-uid', email: nil)

          expect { continue_with(provider) }.not_to change(User, :count)

          expect(response).to redirect_to(new_user_session_path)
          expect(flash[:alert]).to be_present
        end
      end

      context 'when the user cancels or the provider refuses' do
        it 'redirects to the sign in page with an error' do
          mock_omniauth_failure(provider)

          continue_with(provider)

          expect(response).to redirect_to(new_user_session_path)
          follow_redirect!
          expect(response.body).to include('Connexion annulée ou refusée')
          expect(signed_in?).to be(false)
        end
      end

      context 'when already signed in (linking from the profile)' do
        let!(:user) { create(:user, email: 'camille@example.com', password: 'secret123') }

        before { post user_session_path, params: { user: { email: 'camille@example.com', password: 'secret123' } } }

        it 'links the provider even with another e-mail and goes back to the connexion settings' do
          mock_omniauth(provider, uid: 'new-uid', email: 'camille.pro@example.com', email_verified: false)

          continue_with(provider)

          expect(response).to redirect_to(connections_path)
          expect(user.identities.pluck(:provider, :uid, :email))
            .to eq([[provider.to_s, 'new-uid', 'camille.pro@example.com']])
        end

        it 'refuses to link while the address of the account is not confirmed' do
          user.update!(confirmed_at: nil)
          mock_omniauth(provider, uid: 'new-uid')

          expect { continue_with(provider) }.not_to change(Identity, :count)

          expect(response).to redirect_to(connections_path)
          expect(flash[:alert]).to include('Confirme d’abord ton adresse e-mail')
        end

        it 'refuses a provider account already linked to someone else' do
          create(:identity, provider: provider.to_s, uid: 'taken')
          mock_omniauth(provider, uid: 'taken')

          expect { continue_with(provider) }.not_to change(Identity, :count)

          expect(response).to redirect_to(connections_path)
          expect(flash[:alert]).to include('déjà lié à un autre compte')
        end

        it 'goes back to the connexion settings, with the error, when the user cancels at the provider' do
          mock_omniauth_failure(provider)

          continue_with(provider)

          expect(response).to redirect_to(connections_path)
          expect(flash[:alert]).to include('Connexion annulée ou refusée')
        end

        it 'refuses a second account of the same provider' do
          create(:identity, user: user, provider: provider.to_s, uid: 'first')
          mock_omniauth(provider, uid: 'second')

          expect { continue_with(provider) }.not_to change(Identity, :count)

          expect(response).to redirect_to(connections_path)
          expect(flash[:alert]).to be_present
        end
      end
    end
  end

  # Real request phase (no mock): it only builds the redirect to the provider.
  describe 'request phase' do
    before { OmniAuth.config.test_mode = false }

    it 'starts the provider flow when NEW_UI is enabled' do
      post '/auth/google_oauth2'

      # No client id in test: OmniAuth itself fails, past the gate.
      expect(response).to have_http_status(:redirect)
    end

    it 'does not start the provider flow when NEW_UI is disabled' do
      allow(NewUi).to receive(:enabled?).and_return(false)

      post '/auth/google_oauth2'

      expect(response).to have_http_status(:not_found)
    end

    it 'refuses GET (OmniAuth 2: POST with CSRF token only)' do
      get '/auth/google_oauth2'

      expect(response).to have_http_status(:not_found)
    end
  end

  it 'does not expose OmniAuth under the JSON API' do
    expect(Rails.application.routes.url_helpers).not_to respond_to(:api_v1_user_google_oauth2_omniauth_callback_path)
  end
end
