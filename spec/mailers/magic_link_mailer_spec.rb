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

  it 'is written in English for an English speaking user' do
    user.update!(locale: 'en')

    expect(mail.subject).to eq('Your Gifters sign in link')
  end
end
