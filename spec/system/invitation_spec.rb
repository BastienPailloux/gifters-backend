# frozen_string_literal: true

require 'rails_helper'

# Parcours complet invité → membre (GIF-13) : l'admin partage le lien court du cercle, l'invité
# arrive sur la page Bienvenue, s'inscrit par lien magique et atterrit membre dans le cercle.
RSpec.describe 'Joining a circle from its invitation link', type: :system do
  include ActiveJob::TestHelper

  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  let!(:claire) { create(:user, name: 'Claire', email: 'claire@example.com', password: 'secret123') }
  let!(:group) do
    create(:group, name: 'Famille Pailloux').tap do |g|
      g.add_user(claire, 'admin')
      g.add_user(create(:user, name: 'Marc'))
    end
  end
  let!(:invitation) { create(:invitation, group: group, created_by: claire) }

  def sign_in(email, password)
    visit new_user_session_path
    fill_in 'Adresse e-mail', with: email
    fill_in 'Mot de passe', with: password
    click_on 'Se connecter'
  end

  # The admin opens the circle: QR code and the link shown without its scheme.
  def short_link_shown_to_the_admin
    sign_in('claire@example.com', 'secret123')
    visit group_path(group)
    expect(page).to have_css('svg[role="img"][aria-label="QR code du lien d’invitation"]')
    path = URI("http://#{find('[data-testid="invitation-url"]').text}").path
    Capybara.reset_session!
    path
  end

  it 'takes a guest from the short link to the circle, signing up by magic link' do
    path = short_link_shown_to_the_admin

    visit path
    expect(page).to have_css('h1', text: /Claire t’invite dans «.Famille Pailloux.»/)
    expect(page).to have_content('Claire et Marc sont déjà dans le cercle.')
    expect(page).to have_button('Rejoindre avec Apple')
    expect(page).to have_button('Rejoindre avec Google')

    find('summary', text: 'Recevoir un lien par e-mail').click
    fill_in 'Adresse e-mail', with: 'paul@example.com'
    perform_enqueued_jobs { click_on 'Recevoir le lien' }
    expect(page).to have_css('[role="status"]', text: 'Regarde ta boîte mail')

    mail = ActionMailer::Base.deliveries.find { |m| m.to == ['paul@example.com'] }
    visit mail.text_part.body.decoded[%r{/lien-magique/[\w-]+}]
    fill_in 'Ton prénom', with: 'Paul'
    click_on 'Créer mon compte'

    expect(page).to have_css('h1', text: 'Famille Pailloux')
    expect(page).to have_content('Paul (toi)')
    expect(page).to have_content('3 membres')
    expect(group.users.reload.map(&:name)).to include('Paul')
  end

  it 'lets someone already signed in join in one click' do
    create(:user, name: 'Paul', email: 'paul@example.com', password: 'secret123')
    path = short_link_shown_to_the_admin
    sign_in('paul@example.com', 'secret123')

    visit path
    click_on 'Rejoindre le cercle'

    expect(page).to have_css('[role="status"]', text: 'Bienvenue dans')
    expect(page).to have_content('Paul (toi)')
  end

  it 'explains an expired link and asks the inviter for a new one' do
    invitation.update!(expires_at: 1.minute.ago)

    visit short_invitation_path(invitation.code)
    expect(page).to have_css('h1', text: 'Ce lien a expiré')
    expect(page).to have_no_content('Marc')

    perform_enqueued_jobs { click_on 'Demander un nouveau lien à Claire' }

    expect(page).to have_css('[role="status"]', text: 'Claire va recevoir un e-mail')
    expect(ActionMailer::Base.deliveries.map(&:to)).to include(['claire@example.com'])
  end

  it 'lets the admin regenerate the link: the previous one stops working' do
    old_path = short_link_shown_to_the_admin
    sign_in('claire@example.com', 'secret123')
    visit group_path(group)

    accept_confirm { click_on 'Régénérer le lien' }
    expect(page).to have_css('[role="status"]', text: 'Nouveau lien créé')
    expect(find('[data-testid="invitation-url"]').text).not_to end_with(old_path)

    Capybara.reset_session!
    visit old_path
    expect(page).to have_css('h1', text: 'Ce lien a expiré')
  end
end
