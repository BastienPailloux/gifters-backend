# frozen_string_literal: true

require 'rails_helper'

# Prévenir les participants d'un tirage au sort (GIF-12), sans jamais révéler de cible.
RSpec.describe SecretSantaMailer, type: :mailer do
  let(:circle) { create(:group, name: 'Famille Martin') }
  let(:user) { create(:user, name: 'Camille', email: 'camille@example.com', locale: 'fr') }
  let(:marc) { create(:user, name: 'Marc') }
  let(:occasion) { create(:occasion, group: circle, title: 'Noël 2026', secret_santa: true, budget: 40) }
  let(:mail) { described_class.drawn(occasion, user, redraw: false) }

  before { [user, marc].each { |u| create(:membership, user: u, group: circle) } }

  it 'tells the participant the draw is done, in their language, with the budget' do
    expect(mail.to).to eq(['camille@example.com'])
    expect(mail.subject).to eq('Tirage au sort fait : Noël 2026')
    body = mail.html_part.body.decoded
    expect(body).to include('Famille Martin', '40')
    expect(mail.text_part.body.decoded).to include('http://test.example.com/tableau-de-bord')
  end

  it 'never reveals who anyone offers to' do
    create(:secret_santa_assignment, occasion: occasion, giver: user, receiver: marc)

    expect(mail.html_part.body.decoded).not_to include('Marc')
    expect(mail.text_part.body.decoded).not_to include('Marc')
  end

  it 'says the draw was redone' do
    redone = described_class.drawn(occasion, user, redraw: true)
    expect(redone.subject).to eq('Nouveau tirage au sort : Noël 2026')
  end

  it 'is written in English for an English speaking user' do
    user.update!(locale: 'en')
    expect(mail.subject).to eq('Secret Santa draw done: Noël 2026')
  end
end
