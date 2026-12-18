# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::CountdownComponent, type: :component, locale: :fr do
  it 'renders the number of days left, in beurre on encre' do
    render_inline(described_class.new(days: 7))

    expect(page).to have_css('[aria-label="Dans 7 jours"].bg-encre.text-beurre')
    expect(page).to have_css('.font-display', exact_text: '7')
    expect(page).to have_text('jours')
  end

  it 'uses the singular for one day' do
    render_inline(described_class.new(days: 1))

    expect(page).to have_css('[aria-label="Dans 1 jour"]')
  end

  it 'says today on the day itself' do
    render_inline(described_class.new(days: 0))

    expect(page).to have_css('[aria-label="Aujourd’hui"] .font-display', exact_text: 'Jour J')
  end

  it 'computes the days from a date' do
    travel_to Date.new(2026, 12, 18) do
      render_inline(described_class.new(on: Date.new(2026, 12, 25)))
    end

    expect(page).to have_css('[aria-label="Dans 7 jours"]')
  end

  it 'renders nothing once the date has passed' do
    render_inline(described_class.new(days: -1))

    expect(rendered_content).to be_empty
  end

  it 'requires days or a date' do
    expect { described_class.new }.to raise_error(ArgumentError)
  end
end
