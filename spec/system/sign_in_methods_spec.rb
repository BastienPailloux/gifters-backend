# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Sign in with Google, Apple or a magic link', type: :system do
  include ActiveJob::TestHelper

  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  let!(:user) { create(:user, name: 'Camille', email: 'camille@example.com', password: 'secret123') }

  it 'offers Apple, Google, e-mail and magic link on the sign in page' do
    visit new_user_session_path

    expect(page).to have_button('Continuer avec Apple')
    expect(page).to have_button('Continuer avec Google')
    expect(page).to have_content('ou par e-mail')
    expect(page).to have_link('Recevoir plutôt un lien magique')
  end

  it 'signs in with Google' do
    mock_omniauth(:google_oauth2, uid: 'g-1', email: 'camille@example.com')

    visit new_user_session_path
    click_on 'Continuer avec Google'

    expect(page).to have_content('Bonjour Camille')
    expect(page).to have_css('[role="status"]', text: 'Ton compte Google est maintenant lié')
  end

  it 'creates an account with Apple from the sign up page' do
    mock_omniauth(:apple, uid: 'a-1', email: 'alix@privaterelay.appleid.com', name: 'Alix')

    visit new_user_registration_path
    click_on 'Continuer avec Apple'

    expect(page).to have_content('Bonjour Alix')
  end

  it 'signs in with a magic link' do
    visit new_user_session_path
    click_on 'Recevoir plutôt un lien magique'
    fill_in 'Adresse e-mail', with: 'camille@example.com'
    perform_enqueued_jobs { click_on 'Recevoir le lien' }

    expect(page).to have_css('[role="status"]', text: 'Si un compte existe pour cette adresse')
    path = ActionMailer::Base.deliveries.last.text_part.body.decoded[%r{/lien-magique/[\w-]+}]
    visit path
    click_on 'Me connecter'

    expect(page).to have_content('Bonjour Camille')
  end

  it 'links and unlinks Google from the profile' do
    mock_omniauth(:google_oauth2, uid: 'g-1', email: 'camille.pro@example.com')
    visit new_user_session_path
    fill_in 'Adresse e-mail', with: 'camille@example.com'
    fill_in 'Mot de passe', with: 'secret123'
    click_on 'Se connecter'

    click_on 'Connexion et sécurité'
    within('[data-provider="google_oauth2"]') { click_on 'Lier' }

    expect(page).to have_css('[role="status"]', text: 'Ton compte Google est lié.')
    within('[data-provider="google_oauth2"]') do
      expect(page).to have_content('Lié')
      accept_confirm { click_on 'Délier' }
    end
    expect(page).to have_css('[role="status"]', text: 'Google n’est plus lié')
    expect(user.identities.reload).to be_empty
  end
end
