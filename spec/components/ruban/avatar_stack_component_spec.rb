# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::AvatarStackComponent, type: :component, locale: :fr do
  it 'renders overlapping avatars labelled by the list of names' do
    render_inline(described_class.new(names: %w[Claire Marc Bastien]))

    expect(page).to have_css('[role="group"][aria-label="Claire, Marc, Bastien"]')
    expect(page).to have_css('[role="group"] > span', count: 3)
    expect(page).to have_css('[role="group"] > span.-ml-2', count: 2)
  end

  it 'collapses the names beyond the maximum into a counter' do
    render_inline(described_class.new(names: %w[Claire Marc Bastien Léa Tom], max: 3))

    expect(page).to have_css('[role="group"] > span', count: 4)
    expect(page).to have_css('span', exact_text: '+2')
  end

  it 'renders nothing without names' do
    render_inline(described_class.new(names: []))

    expect(page).to have_no_css('[role="group"]')
  end
end
