# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Web authentication (session)', type: :system do
  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  let!(:user) { create(:user, name: 'Camille', email: 'camille@example.com', password: 'secret123') }

  def sign_in_with(email, password)
    fill_in 'Adresse e-mail', with: email
    fill_in 'Mot de passe', with: password
    click_on 'Se connecter'
  end

  def cookie(name)
    page.driver.browser.cookies.find { |cookie| cookie.name == name }
  end

  describe 'sign in' do
    it 'signs the user in and keeps them signed in with a persistent cookie' do
      visit new_user_session_path

      expect(page).to have_css('h1', text: 'Content de te revoir')
      sign_in_with('camille@example.com', 'secret123')

      expect(page).to have_current_path(dashboard_path)
      expect(page).to have_content('Bonjour Camille')
      # "Se souvenir de moi" by default: the native app stays signed in.
      remember = cookie('remember_user_token')
      expect(remember).to be_present
      expect(remember.expires).to be > 11.months.from_now
    end

    it 'ignores the email case and surrounding spaces' do
      visit new_user_session_path
      sign_in_with('  Camille@Example.com ', 'secret123')

      expect(page).to have_content('Bonjour Camille')
    end

    it 'shows a translated error with a wrong password and stays signed out' do
      visit new_user_session_path
      sign_in_with('camille@example.com', 'wrong-password')

      expect(page).to have_css('[role="alert"]', text: 'Adresse e-mail ou mot de passe incorrect.')
      expect(page).to have_field('Adresse e-mail', with: 'camille@example.com')
      expect(cookie('remember_user_token')).to be_nil

      visit dashboard_path
      expect(page).to have_current_path(new_user_session_path)
    end

    it 'shows the same error for an unknown email' do
      visit new_user_session_path
      sign_in_with('nobody@example.com', 'secret123')

      expect(page).to have_css('[role="alert"]', text: 'Adresse e-mail ou mot de passe incorrect.')
    end

    it 'never signs in a managed (child) account' do
      create(:managed_user, parent: user, name: 'Léo', email: 'leo@example.com', password: 'secret123')

      visit new_user_session_path
      sign_in_with('leo@example.com', 'secret123')

      expect(page).to have_css('[role="alert"]', text: 'Ce profil est géré par un parent')
      visit dashboard_path
      expect(page).to have_current_path(new_user_session_path)
    end

    it 'brings the user back to the page they asked for (e.g. an invitation link)' do
      visit dashboard_path(depuis: 'invitation')

      expect(page).to have_current_path(new_user_session_path)
      expect(page).to have_css('[role="alert"]', text: 'Connecte-toi pour continuer.')
      sign_in_with('camille@example.com', 'secret123')

      expect(page).to have_current_path(dashboard_path(depuis: 'invitation'))
    end
  end

  describe 'sign out' do
    it 'signs the user out and forgets the persistent cookie' do
      visit new_user_session_path
      sign_in_with('camille@example.com', 'secret123')
      expect(page).to have_content('Bonjour Camille')

      click_on 'Se déconnecter'

      expect(page).to have_current_path(new_user_session_path)
      expect(page).to have_css('[role="status"]', text: 'À bientôt !')
      expect(cookie('remember_user_token')).to be_nil
      visit dashboard_path
      expect(page).to have_current_path(new_user_session_path)
    end
  end

  describe 'sign up' do
    it 'creates an account and signs the new user in' do
      visit new_user_session_path
      click_on 'Crée ton cercle'

      fill_in 'Prénom', with: 'Alix'
      fill_in 'Adresse e-mail', with: 'alix@example.com'
      fill_in 'Mot de passe', with: 'secret123'
      click_on 'Créer mon compte'

      expect(page).to have_content('Bonjour Alix')
      expect(User.find_by(email: 'alix@example.com')).to be_standard
      expect(cookie('remember_user_token')).to be_present
    end

    it 'shows translated errors when the form is invalid' do
      visit new_user_registration_path

      fill_in 'Prénom', with: ''
      fill_in 'Adresse e-mail', with: 'camille@example.com'
      fill_in 'Mot de passe', with: '123'
      click_on 'Créer mon compte'

      expect(page).to have_css('[role="alert"]', text: 'Adresse e-mail est déjà utilisé(e)')
      expect(page).to have_css('[role="alert"]', text: 'Mot de passe est trop court')
      expect(page).to have_css('[role="alert"]', text: 'Prénom doit être rempli(e)')
    end
  end

  describe 'password reset' do
    def reset_link_path
      mail = ActionMailer::Base.deliveries.last
      expect(mail.to).to eq(['camille@example.com'])
      url = mail.html_part ? mail.html_part.body.decoded : mail.body.decoded
      URI.parse(url[%r{https?://[^"\s<]+/mot-de-passe/modifier\?reset_password_token=[^"\s<]+}]).request_uri
    end

    it 'sends a reset link that lets the user choose a new password' do
      visit new_user_session_path
      click_on "Oublié\u00A0?"

      fill_in 'Adresse e-mail', with: 'camille@example.com'
      click_on 'Recevoir le lien'

      expect(page).to have_css('[role="status"]', text: 'tu vas recevoir un e-mail')
      expect(page).to have_current_path(new_user_session_path)

      visit reset_link_path
      fill_in 'Nouveau mot de passe', with: 'nouveau-secret'
      click_on 'Changer mon mot de passe'

      expect(page).to have_content('Bonjour Camille')
      click_on 'Se déconnecter'
      sign_in_with('camille@example.com', 'nouveau-secret')
      expect(page).to have_content('Bonjour Camille')
    end

    it 'refuses an invalid reset token' do
      visit edit_user_password_path(reset_password_token: 'not-a-token')
      fill_in 'Nouveau mot de passe', with: 'nouveau-secret'
      click_on 'Changer mon mot de passe'

      expect(page).to have_css('[role="alert"]', text: "Le lien de réinitialisation n'est pas valide")
      expect(user.reload.valid_password?('secret123')).to be true
    end
  end
end
