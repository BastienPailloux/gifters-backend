# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Styleguide', type: :request do
  it 'shows the Ruban tokens and components' do
    get '/styleguide'

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq('text/html')
    ['Couleurs', 'Typographie', 'Boutons', 'Statuts', 'Pastilles', 'Bande « secret »', 'Carte cadeau', 'Avatars',
     'Compte à rebours', 'Barre de progression', 'Lien produit', 'Champ et vignettes', 'Choix segmenté',
     'Contrastes'].each do |section|
      expect(response.body).to include(section)
    end
  end

  it 'renders the components in French, the language of the charte' do
    get '/styleguide'

    expect(response.body).to include('Réservé par toi').and include('Paul ne voit pas cette section')
  end

  it 'lists every text pair with its contrast ratio' do
    get '/styleguide'

    expect(response.body).to include('Ruban sur Kraft').and include('4.13')
  end

  it 'is not routed when the constraint is off (production)' do
    allow(StyleguideConstraint).to receive(:matches?).and_return(false)

    get '/styleguide'

    expect(response).to have_http_status(:not_found)
  end

  it 'serves the stylesheet with fingerprinted, self-hosted font URLs' do
    get ActionController::Base.helpers.asset_path('tailwind.css')

    expect(response).to have_http_status(:ok)
    %w[inter-latin-variable.woff2 bricolage-grotesque-latin-variable.woff2].each do |font|
      expect(response.body).to include(%(url("#{ActionController::Base.helpers.asset_path(font)}")))
    end
  end
end
