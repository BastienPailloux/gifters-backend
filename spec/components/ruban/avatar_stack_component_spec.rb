# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::AvatarStackComponent, type: :component, locale: :fr do
  it 'renders overlapping avatars labelled by the list of names' do
    render_inline(described_class.new(names: %w[Claire Marc Bastien]))

    expect(page).to have_css('[role="img"][aria-label="Claire, Marc, Bastien"]')
    expect(page).to have_css('[role="img"] > span[aria-hidden="true"]', count: 3)
    expect(page).to have_css('[role="img"] > span.-ml-2', count: 2)
  end

  it 'collapses the names beyond the maximum into a counter' do
    render_inline(described_class.new(names: %w[Claire Marc Bastien Léa Tom], max: 3))

    expect(page).to have_css('[role="img"] > span', count: 4)
    expect(page).to have_css('span', exact_text: '+2')
  end

  it 'renders nothing without names' do
    render_inline(described_class.new(names: []))

    expect(page).to have_no_css('[role="img"]')
  end

  it 'rejects a maximum below one' do
    expect { described_class.new(names: %w[Claire], max: 0) }.to raise_error(ArgumentError, /max/)
  end
end
