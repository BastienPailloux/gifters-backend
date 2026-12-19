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
end
