# frozen_string_literal: true

require 'rails_helper'

# Le serveur raisonne en UTC ; le fuseau de l'utilisateur est appliqué par le
# navigateur (voir le contrôleur Stimulus countdown).
RSpec.describe 'Fuseau horaire du serveur' do
  it 'reste en UTC' do
    expect(Time.zone.name).to eq('UTC')
  end
end
