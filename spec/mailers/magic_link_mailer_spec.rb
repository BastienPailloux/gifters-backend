# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MagicLinkMailer, type: :mailer do
  let(:user) { create(:user, name: 'Camille', email: 'camille@example.com', locale: 'fr') }
  let(:mail) { described_class.sign_in_link(user, 'raw-token') }

  it 'sends the link to the user, in their language' do
    expect(mail.to).to eq(['camille@example.com'])
    expect(mail.from).to eq(['noreply@gifters.fr'])
    expect(mail.subject).to eq('Ton lien de connexion à Gifters')
    expect(mail.html_part.body.decoded).to include('http://test.example.com/lien-magique/raw-token')
    expect(mail.text_part.body.decoded).to include('http://test.example.com/lien-magique/raw-token')
    expect(mail.html_part.body.decoded).to include('15 minutes')
  end

  it 'links to the web origin (WEB_ORIGIN) rather than the API host' do
    allow(WebOrigin).to receive(:url_options).and_return(host: 'gifters.fr', protocol: 'https')

    expect(mail.html_part.body.decoded).to include('https://gifters.fr/lien-magique/raw-token')
    expect(mail.text_part.body.decoded).to include('https://gifters.fr/lien-magique/raw-token')
  end

  it 'is written in English for an English speaking user' do
    user.update!(locale: 'en')

    expect(mail.subject).to eq('Your Gifters sign in link')
  end

  # Inscription depuis une invitation (GIF-13)
  describe '.sign_up_link' do
    let(:admin) { create(:user, name: 'Claire', locale: 'fr') }
    let(:group) { create(:group, name: 'Famille Pailloux').tap { |g| g.add_user(admin, 'admin') } }
    let(:invitation) { create(:invitation, group: group, created_by: admin) }
    let(:mail) { described_class.sign_up_link('paul@example.com', 'raw-token', invitation) }

    it 'sends the link to the address, in the language of the inviter' do
      expect(mail.to).to eq(['paul@example.com'])
      expect(mail.subject).to match(/\AClaire t’invite dans «.Famille Pailloux.» sur Gifters\z/)
      expect(mail.html_part.body.decoded).to include('http://test.example.com/lien-magique/raw-token')
      expect(mail.text_part.body.decoded).to include('http://test.example.com/lien-magique/raw-token')
      expect(mail.text_part.body.decoded).to include('15 minutes')
    end

    it 'is written in English when the inviter speaks English' do
      admin.update!(locale: 'en')

      expect(mail.subject).to eq('Claire invites you to “Famille Pailloux” on Gifters')
    end
  end
end
