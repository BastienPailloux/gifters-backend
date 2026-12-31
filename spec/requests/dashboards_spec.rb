# frozen_string_literal: true

require 'rails_helper'

# Tableau de bord provisoire (GIF-19) : il montre déjà les tirages au sort à venir (GIF-12),
# où mène l'e-mail « Voir mon tirage ».
RSpec.describe 'Tableau de bord', type: :request do
  include Devise::Test::IntegrationHelpers

  let(:circle) { create(:group) }
  let(:people) { %w[Alice Bob Claire].map { |name| create(:user, name: name, locale: 'fr') } }
  let(:alice) { people.first }
  let!(:occasion) { create(:occasion, group: circle, title: 'Noël en famille', secret_santa: true, budget: 40) }

  before do
    allow(NewUi).to receive(:enabled?).and_return(true)
    people.each { |u| create(:membership, user: u, group: circle) }
  end

  it 'links to the reminder settings (GIF-16)' do
    sign_in alice, scope: :user

    get dashboard_path

    expect(response.parsed_body.at_css("a[href='#{notification_settings_path}']").text).to eq('Rappels')
  end

  it 'shows the viewer’s own Secret Santa target for the upcoming occasions' do
    occasion.draw!
    target = occasion.secret_santa_assignments.find_by(giver: alice).receiver
    sign_in alice, scope: :user

    get dashboard_path

    expect(response.body).to include('Noël en famille', "Tu offres à #{target.name}")
    (people - [alice, target]).each { |other| expect(response.body).not_to include("à #{other.name}") }
  end

  it 'leaves out past occasions and occasions without a draw' do
    create(:occasion, group: circle, title: 'Sans tirage')
    sign_in alice, scope: :user
    travel_to(occasion.date + 1)

    get dashboard_path

    expect(response.body).not_to include('Noël en famille', 'Sans tirage')
  end

  describe 'Dans tes cercles (GIF-15)' do
    let(:bob) { people.second }
    let(:claire) { people.third }

    it 'shows the activity of the circles, grouped' do
      christmas = create(:occasion, group: circle, title: 'Noël')
      2.times { create(:gift_idea, created_by: claire, recipients: [claire], occasion: christmas) }
      sign_in alice, scope: :user

      get dashboard_path

      expect(response.body).to include('Dans tes cercles', 'a ajouté 2 souhaits pour Noël')
    end

    # Critère d'acceptation : rien ne fuit un cadeau vers son destinataire.
    it 'never tells the recipient about a group gift for them' do
      gift = create(:gift_idea, created_by: bob, recipients: [alice], title: 'Maison de poupée', price: 80)
      gift.start_group_gift!(bob, amount: 20)
      gift.contribute!(claire, 30)
      sign_in alice, scope: :user

      get dashboard_path

      expect(response.body).not_to include('Maison de poupée', 'participe')
    end
  end
end
