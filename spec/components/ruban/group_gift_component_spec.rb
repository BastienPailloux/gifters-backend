# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::GroupGiftComponent, type: :component, locale: :fr do
  let(:contributions) { [%w[Claire 50], %w[Marc 40]].map { |name, amount| { name: name, amount: amount.to_i } } }

  def render_pot(**options)
    render_inline(described_class.new(organizer: 'Claire', goal: 120, contributions: contributions, **options))
  end

  it 'shows the collected amount over the goal and a labelled gauge' do
    render_pot

    expect(page).to have_css('strong', text: 'Cadeau à plusieurs')
    expect(page).to have_css('.tabular-nums', text: "90\u00A0/\u00A0120\u00A0€")
    expect(page).to have_css('[role="progressbar"][aria-valuenow="90"][aria-valuemax="120"]')
  end

  it 'says who organizes and what is left to fund' do
    render_pot

    expect(page).to have_text("Claire organise · il manque 30\u00A0€")
    expect(page).to have_css('[role="img"][aria-label="Claire, Marc"]')
  end

  it 'lists participants and amounts, with what each owes the organizer' do
    render_pot

    expect(page).to have_css('li', text: "Claire 50\u00A0€")
    expect(page).to have_css('li', text: "Marc 40\u00A0€")
    expect(page).to have_text("Fini les remboursements oubliés\u00A0: chacun voit ce qu’il doit à Claire.")
  end

  it 'shows the share of the viewer' do
    render_pot(my_share: 30)

    expect(page).to have_text("Ta part\u00A0: 30\u00A0€")
  end

  it 'hides the share of a non participant' do
    render_pot(my_share: 0)

    expect(page).to have_no_text('Ta part')
  end

  it 'says when the goal is reached' do
    render_inline(described_class.new(organizer: 'Claire', goal: 90, contributions: contributions))

    expect(page).to have_text('Claire organise · objectif atteint')
  end

  it 'renders the actions slot' do
    render_inline(described_class.new(organizer: 'Claire', goal: 120, contributions: contributions)) do |pot|
      pot.with_actions { 'Participer' }
    end

    expect(page).to have_css('div.flex', text: 'Participer')
  end

  it 'builds itself from a gift idea for a viewer' do
    circle = create(:group)
    claire, marc, lea = create_list(:user, 3)
    [claire, marc, lea].each { |u| create(:membership, user: u, group: circle) }
    idea = build(:gift_idea, created_by: lea, recipients: [lea], price: 120, group_gift_allowed: true)
    idea.save!(validate: false)
    idea.start_group_gift!(claire, amount: 50)
    idea.contribute!(marc, 40)

    render_inline(described_class.for(idea, viewer: marc))

    expect(page).to have_text("#{claire.name} organise · il manque 30\u00A0€")
    expect(page).to have_text("Ta part\u00A0: 40\u00A0€")
  end

  it 'renders nothing for the recipient or the parent of a managed recipient (.for)' do
    circle = create(:group)
    parent = create(:user)
    child = create(:managed_user, parent: parent)
    claire = create(:user)
    [parent, child, claire].each { |u| create(:membership, user: u, group: circle) }
    idea = build(:gift_idea, created_by: parent, recipients: [child], price: 120, group_gift_allowed: true)
    idea.save!(validate: false)
    idea.start_group_gift!(claire, amount: 50)

    [parent, child].each do |viewer|
      render_inline(described_class.for(idea, viewer: viewer))
      expect(rendered_content).to be_blank
    end
  end

  it 'is translated in English' do
    I18n.with_locale(:en) { render_pot(my_share: 30) }

    expect(page).to have_text('Claire is organizing · €30 to go')
    expect(page).to have_text('Your share: €30')
  end
end
