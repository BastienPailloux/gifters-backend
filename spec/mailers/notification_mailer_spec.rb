# frozen_string_literal: true

require 'rails_helper'

# E-mails des rappels et notifications (GIF-16) : design « Ruban », langue de la personne, lien de
# désinscription en un clic (dans le message et en en-tête List-Unsubscribe).
RSpec.describe NotificationMailer, type: :mailer do
  let(:circle) { create(:group, name: 'Famille Martin') }
  let(:camille) { create(:user, name: 'Camille', email: 'camille@example.com', locale: 'fr') }
  let(:claire) { create(:user, name: 'Claire') }

  before { [camille, claire].each { |user| create(:membership, user: user, group: circle) } }

  def notify(kind, subject: nil, data: {}, user: camille)
    Notification.create!(user: user, kind: kind, key: SecureRandom.hex, subject: subject, data: data)
  end

  def html(mail) = mail.html_part.body.decoded
  def text(mail) = mail.text_part.body.decoded

  shared_examples 'a notification e-mail' do |preference|
    it 'is sent to the person' do
      expect(mail.to).to eq(['camille@example.com'])
    end

    it 'offers a one click unsubscribe, in the message and in the headers' do
      url = "http://test.example.com/desinscription?token=#{CGI.escape(camille.unsubscribe_token)}&type=#{preference}"

      expect(html(mail)).to include(ERB::Util.html_escape(url))
      expect(text(mail)).to include(url)
      expect(mail['List-Unsubscribe'].value).to eq("<#{url}>")
      expect(mail['List-Unsubscribe-Post'].value).to eq('List-Unsubscribe=One-Click')
    end

    it 'links to the reminder settings' do
      expect(text(mail)).to include('http://test.example.com/profil/rappels')
    end
  end

  describe '#occasion_reminder' do
    let(:occasion) { create(:occasion, group: circle, title: 'Noël', date: Date.current + 30) }
    let(:mail) do
      described_class.occasion_reminder(notify('occasion_reminder', subject: occasion, data: { 'offset' => 30 }))
    end

    it_behaves_like 'a notification e-mail', 'occasion_reminder'

    it 'says how many days are left, for which circle' do
      expect(mail.subject).to eq("Noël dans 30\u00A0jours")
      expect(html(mail)).to include('Famille Martin')
      expect(text(mail)).to include('http://test.example.com/tableau-de-bord')
    end

    it 'counts the days on the day it is sent' do
      occasion.update!(date: Date.current + 1)

      expect(mail.subject).to eq('Noël demain')
    end

    it 'names a birthday after the person' do
      lea = create(:user, name: 'Léa').tap { |user| create(:membership, user: user, group: circle) }
      occasion.update!(kind: 'birthday', title: nil, celebrated_user: lea, date: Date.current + 7)

      expect(mail.subject).to eq("Anniversaire de Léa dans 7\u00A0jours")
    end

    it 'is written in English for an English speaking person' do
      camille.update!(locale: 'en')

      expect(mail.subject).to eq('Noël in 30 days')
    end

    it 'sends nothing once the person turned the reminder off' do
      camille.update!(notify_occasion_reminders: false)

      expect(mail.message).to be_a(ActionMailer::Base::NullMail)
    end

    it 'sends nothing once the occasion is past' do
      occasion.update!(date: Date.current - 1)

      expect(mail.message).to be_a(ActionMailer::Base::NullMail)
    end
  end

  describe '#new_wishes' do
    let(:christmas) { create(:occasion, group: circle, title: 'Noël') }
    let(:mail) do
      described_class.new_wishes(notify('new_wishes', data: { 'since' => 1.day.ago.iso8601,
                                                              'before' => Time.current.iso8601 }))
    end

    before do
      Activity.delete_all
      travel_to(2.hours.ago) do
        2.times do
          build(:gift_idea, created_by: claire, recipients: [claire], occasion: christmas, title: 'Lego')
            .save!(validate: false)
        end
      end
    end

    it_behaves_like 'a notification e-mail', 'new_wishes'

    it 'sums up the new wishes of the day' do
      expect(mail.subject).to eq('2 nouveaux souhaits dans tes cercles')
      expect(html(mail)).to include('<strong>Claire</strong> a ajouté 2 souhaits pour Noël')
      expect(text(mail)).to include('Claire a ajouté 2 souhaits pour Noël')
    end

    it 'sends nothing when the wishes are no longer visible' do
      GiftIdea.find_each(&:destroy!)

      expect(mail.message).to be_a(ActionMailer::Base::NullMail)
    end
  end

  describe '#discussion' do
    let(:idea) do
      build(:gift_idea, created_by: camille, recipients: [create(:user)], title: 'Vélo').tap do |gift|
        gift.save!(validate: false)
        create(:membership, user: gift.recipients.first, group: circle)
      end
    end
    let!(:first) { Comment.create!(gift_idea: idea, user: claire, body: 'Je prends la selle ?') }
    let!(:last) { Comment.create!(gift_idea: idea, user: claire, body: 'Et le casque.') }
    let(:mail) do
      described_class.discussion(notify('discussion', subject: idea, data: { 'after_id' => 0, 'last_id' => last.id }))
    end

    it_behaves_like 'a notification e-mail', 'discussion'

    it 'shows the new messages and links to the discussion' do
      expect(mail.subject).to eq("2 nouveaux messages sur «\u00A0Vélo\u00A0»")
      expect(html(mail)).to include('Claire', 'Je prends la selle ?', 'Et le casque.')
      expect(text(mail)).to include("http://test.example.com/cadeaux/#{idea.id}/discussion")
    end

    it 'sends nothing to someone who no longer sees the discussion' do
      idea.recipients << camille

      expect(mail.message).to be_a(ActionMailer::Base::NullMail)
    end

    it 'sends nothing once the messages are deleted' do
      [first, last].each(&:destroy!)

      expect(mail.message).to be_a(ActionMailer::Base::NullMail)
    end
  end
end
