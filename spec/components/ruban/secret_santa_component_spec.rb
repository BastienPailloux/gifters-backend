# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::SecretSantaComponent, type: :component, locale: :fr do
  it 'tells the participant who they offer to, with the common budget and a link to the wish list' do
    render_inline(described_class.new(drawn: true, budget: 40,
                                      targets: [{ giver: nil, receiver: 'Marc', url: '/listes/marc' }]))

    expect(page).to have_css('strong', text: 'Tirage au sort')
    expect(page).to have_text("Tu offres à Marc · budget 40\u00A0€")
    expect(page).to have_link('Voir', href: '/listes/marc')
  end

  it 'shows the target of a managed child under the child’s name' do
    render_inline(described_class.new(drawn: true, budget: nil,
                                      targets: [{ giver: 'Léa', receiver: 'Paul', url: nil }]))

    expect(page).to have_text('Léa offre à Paul')
    expect(page).to have_no_link('Voir')
    expect(page).to have_no_text('budget')
  end

  it 'only says the draw is done to someone without a target (the admin)' do
    render_inline(described_class.new(drawn: true, budget: 40, targets: []))

    expect(page).to have_text('Tirage au sort fait')
    expect(page).to have_no_text('offres')
  end

  it 'says the draw is not done yet' do
    render_inline(described_class.new(drawn: false, budget: 40, targets: []))
    expect(page).to have_text('Le tirage au sort n’est pas encore fait')
  end

  describe '.for' do
    let(:circle) { create(:group) }
    let(:alice) { create(:user, name: 'Alice') }
    let(:people) { [alice] + %w[Bob Claire].map { |n| create(:user, name: n) } }
    let(:occasion) { create(:occasion, group: circle, secret_santa: true, budget: 40) }

    before { people.each { |u| create(:membership, user: u, group: circle) } }

    it 'shows the viewer only their own target' do
      occasion.draw!
      target = occasion.secret_santa_assignments.find_by(giver: alice).receiver

      render_inline(described_class.for(occasion, viewer: alice, wishlist_url: ->(user) { "/listes/#{user.id}" }))

      expect(page).to have_text("Tu offres à #{target.name}")
      expect(page).to have_link('Voir', href: "/listes/#{target.id}")
      expect(page).to have_css('p', text: /offres? à/, count: 1)
    end

    it 'renders nothing when the draw is not enabled, or for someone outside the circle' do
      occasion.update!(secret_santa: false)
      expect(render_inline(described_class.for(occasion, viewer: alice)).to_html).to be_empty

      occasion.update!(secret_santa: true)
      expect(render_inline(described_class.for(occasion, viewer: create(:user))).to_html).to be_empty
    end
  end
end
