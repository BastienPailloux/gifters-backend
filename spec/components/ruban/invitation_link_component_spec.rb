# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::InvitationLinkComponent, type: :component, locale: :fr do
  let(:admin) { create(:user, name: 'Claire') }
  let(:group) { create(:group, name: 'Famille Pailloux').tap { |g| g.add_user(admin, 'admin') } }

  context 'with an active link' do
    let(:invitation) do
      travel_to(Time.utc(2026, 12, 19, 10)) { create(:invitation, group: group, created_by: admin, code: 'k7p2-mx') }
    end

    before do
      allow(WebOrigin).to receive(:url_options).and_return(host: 'gifters.fr', protocol: 'https')
      render_inline(described_class.new(group: group, invitation: invitation))
    end

    it 'shows the short link without its scheme, a copy button, and when it expires' do
      expect(page).to have_css('h2', text: 'Inviter dans le cercle')
      expect(page).to have_text('gifters.fr/i/k7p2-mx')
      expect(page).to have_no_text('https://gifters.fr/i/k7p2-mx')
      expect(page).to have_button('Copier')
      expect(page).to have_css('[data-clipboard-text-value="https://gifters.fr/i/k7p2-mx"]')
      expect(page).to have_text('Valable jusqu’au samedi 26 décembre')
    end

    it 'draws the QR code of the link as an accessible inline SVG' do
      expect(page).to have_css('svg[role="img"][aria-label="QR code du lien d’invitation"]')
      expect(page.native.to_html).not_to include('<?xml')
    end

    it 'lets the admin regenerate or disable the link, and send it by e-mail' do
      expect(page).to have_button('Régénérer le lien')
      expect(page).to have_button('Désactiver le lien')
      expect(page).to have_field('E-mail de la personne à inviter')
      expect(page).to have_button('Envoyer')
    end
  end

  it 'offers to create a link when none is active' do
    render_inline(described_class.new(group: group, invitation: nil))

    expect(page).to have_text('Aucun lien actif')
    expect(page).to have_button('Créer un lien')
    expect(page).to have_no_button('Copier')
    expect(page).to have_no_css('svg[role="img"]')
  end
end
