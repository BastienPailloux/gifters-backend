# frozen_string_literal: true

require 'rails_helper'

# Parcours complet GIF-14 : Claire partage sa liste par lien, un visiteur sans compte réserve un
# souhait puis annule, Claire régénère le lien et l'ancienne adresse n'ouvre plus rien.
RSpec.describe 'Sharing a wish list by link', type: :system do
  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  let!(:claire) { create(:user, name: 'Claire', email: 'claire@example.com', password: 'secret123') }
  let!(:pull) { create(:gift_idea, title: 'Pull', created_by: claire, recipients: [claire]) }

  def sign_in_claire
    visit new_user_session_path
    fill_in 'Adresse e-mail', with: 'claire@example.com'
    fill_in 'Mot de passe', with: 'secret123'
    click_on 'Se connecter'
  end

  def shared_url
    find('[data-testid="list-share-url"]').value
  end

  it 'lets a visitor without an account reserve then cancel, until the link is regenerated' do
    sign_in_claire
    click_on 'Créer un lien'
    expect(page).to have_css('[role="status"]', text: 'Lien créé. Envoie-le')
    old_url = shared_url

    Capybara.using_session(:visitor) do
      visit old_url
      expect(page).to have_css('h1', text: 'La liste de Claire')
      within('li', text: 'Pull') do
        fill_in 'Ton prénom', with: 'Paul'
        click_on 'Je m’en occupe'
      end
      expect(page).to have_content('C’est noté')
      expect(page).to have_content('Tu t’en occupes')
      expect(page).to have_button('Annuler')
      expect(pull.reload.status).to eq('reserved')
      expect(pull.buyer.name).to eq('Paul')

      click_on 'Annuler'
      expect(page).to have_content('Réservation annulée')
      expect(page).to have_button('Je m’en occupe')
      expect(pull.reload.status).to eq('available')
    end

    accept_confirm { click_on 'Nouveau lien' }
    expect(page).to have_css('[role="status"]', text: 'Nouveau lien créé')
    expect(shared_url).not_to eq(old_url)

    Capybara.using_session(:visitor) do
      visit old_url
      expect(page).to have_content('Ce lien n’est plus valide')
    end
  end
end
