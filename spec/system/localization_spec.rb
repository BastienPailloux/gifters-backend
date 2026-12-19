# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Language of the interface', type: :system do
  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  let!(:user) { create(:user, name: 'Camille', email: 'camille@example.com', password: 'secret123', locale: nil) }

  def sign_in_with(email_label, password_label, submit)
    fill_in email_label, with: 'camille@example.com'
    fill_in password_label, with: 'secret123'
    click_on submit
  end

  it 'is French by default' do
    visit new_user_session_path

    expect(page).to have_css('html[lang="fr"]')
    expect(page).to have_css('h1', text: 'Content de te revoir')
  end

  it 'switches the whole interface and keeps the choice' do
    visit new_user_session_path
    within('fieldset', text: 'Langue') { click_on 'English' }

    expect(page).to have_css('html[lang="en"]')
    expect(page).to have_css('h1', text: 'Good to see you again')
    expect(page).to have_css('button[aria-pressed="true"]', text: 'English')

    visit new_user_registration_path
    expect(page).to have_css('h1', text: 'Create your account')
  end

  it 'saves the language of the signed in user, used on their next sign in' do
    visit new_user_session_path
    sign_in_with('Adresse e-mail', 'Mot de passe', 'Se connecter')
    expect(page).to have_content('Bonjour Camille')

    within('fieldset', text: 'Langue') { click_on 'English' }
    expect(page).to have_content('Hello Camille')
    expect(user.reload.locale).to eq('en')

    click_on 'Sign out'
    page.driver.browser.cookies.clear
    visit new_user_session_path
    expect(page).to have_css('h1', text: 'Content de te revoir')

    sign_in_with('Adresse e-mail', 'Mot de passe', 'Se connecter')
    expect(page).to have_content('Hello Camille')
  end
end
