# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::SecretBandComponent, type: :component, locale: :fr do
  it 'tells who cannot see the section, on a hatched band' do
    render_inline(described_class.new(hidden_from: 'Paul'))

    expect(page).to have_css('[role="note"].bg-hachures-secret', text: 'Paul ne voit pas cette section')
    expect(page).to have_css('[role="note"] svg[aria-hidden="true"]')
  end

  it 'accepts a custom message as content' do
    render_inline(described_class.new.with_content('Léa et ses parents ne voient pas ce qui suit'))

    expect(page).to have_css('[role="note"]', text: 'Léa et ses parents ne voient pas ce qui suit')
  end

  it 'escapes the name' do
    render_inline(described_class.new(hidden_from: '<b>Paul</b>'))

    expect(page).to have_no_css('b')
    expect(page).to have_text('<b>Paul</b> ne voit pas cette section')
  end
end
