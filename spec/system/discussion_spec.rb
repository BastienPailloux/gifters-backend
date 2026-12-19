# frozen_string_literal: true

require 'rails_helper'

# Discussion sur un cadeau en direct (GIF-11) : deux sessions, sans recharger la page.
RSpec.describe 'Discussion on a gift', type: :system do
  let(:circle) { create(:group) }
  let(:paul) { create(:user, name: 'Paul') }
  let!(:claire) { create(:user, name: 'Claire', email: 'claire@example.com', password: 'secret123') }
  let!(:marc) { create(:user, name: 'Marc', email: 'marc@example.com', password: 'secret123') }
  let!(:idea) do
    [paul, claire, marc].each { |user| create(:membership, user: user, group: circle) }
    build(:gift_idea, created_by: claire, recipients: [paul], title: 'Platine vinyle').tap do |idea|
      idea.save!(validate: false)
    end
  end

  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  def open_discussion_as(email)
    visit gift_idea_comments_path(idea)
    fill_in 'Adresse e-mail', with: email
    fill_in 'Mot de passe', with: 'secret123'
    click_on 'Se connecter'
    expect(page).to have_css('h2', text: 'Discussion')
    # Subscribed to DiscussionChannel before anything is sent
    expect(page).to have_css('turbo-cable-stream-source[connected]', visible: :all)
  end

  it 'shows a message to the other members as soon as it is sent, with the counter' do
    using_session(:marc) { open_discussion_as('marc@example.com') }
    using_session(:claire) do
      open_discussion_as('claire@example.com')
      expect(page).to have_text('Pas encore de message')

      fill_in 'Message', with: 'Je la commande vendredi.'
      click_on 'Envoyer'

      expect(page).to have_css('li', text: 'Je la commande vendredi.')
      expect(page).to have_field('Message', with: '')
    end

    using_session(:marc) do
      expect(page).to have_css('li', text: 'Claire')
      expect(page).to have_css('li', text: 'Je la commande vendredi.')
      expect(page).to have_css('h2', text: 'Discussion · 1')
      expect(page).to have_no_text('Pas encore de message')
      # Not his message: no delete button
      expect(page).to have_no_button('Supprimer')
    end
  end

  it 'removes a message deleted by its author from every page' do
    idea.comments.create!(user: claire, body: 'Oups, mauvais cadeau')

    using_session(:marc) do
      open_discussion_as('marc@example.com')
      expect(page).to have_css('h2', text: 'Discussion · 1')
    end
    using_session(:claire) do
      open_discussion_as('claire@example.com')
      accept_confirm { click_on 'Supprimer' }
      expect(page).to have_no_text('Oups, mauvais cadeau')
    end

    using_session(:marc) do
      expect(page).to have_no_text('Oups, mauvais cadeau')
      expect(page).to have_css('h2', exact_text: 'Discussion')
      expect(page).to have_text('Pas encore de message')
    end
  end
end
