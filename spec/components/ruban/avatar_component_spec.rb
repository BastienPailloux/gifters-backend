# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::AvatarComponent, type: :component do
  it 'renders the initial of a single name, labelled by the full name' do
    render_inline(described_class.new(name: 'Claire'))

    expect(page).to have_css('span[role="img"][aria-label="Claire"]', text: 'C')
  end

  it 'renders two initials for a full name' do
    render_inline(described_class.new(name: 'jean-paul dupont'))

    expect(page).to have_css('span', exact_text: 'JD')
  end

  it 'gives the same name the same tone every time' do
    first = render_inline(described_class.new(name: 'Marc')).to_html
    second = render_inline(described_class.new(name: 'Marc')).to_html

    expect(first).to eq(second)
  end

  it 'accepts an explicit tone' do
    render_inline(described_class.new(name: 'Marc', tone: :encre))

    expect(page).to have_css('span.bg-encre.text-beurre')
  end

  it 'can be decorative when the name is written next to it' do
    render_inline(described_class.new(name: 'Claire', decorative: true))

    expect(page).to have_css('span[aria-hidden="true"]', text: 'C')
    expect(page).to have_no_css('[role="img"]')
  end

  it 'renders a placeholder for a blank name' do
    render_inline(described_class.new(name: ' '))

    expect(page).to have_css('span', exact_text: '?')
  end

  it 'replaces the initials by its content, e.g. a "+2" counter on kraft' do
    render_inline(described_class.new(name: '2 autres', tone: :kraft).with_content('+2'))

    expect(page).to have_css('span.bg-kraft.text-encre[aria-label="2 autres"]', exact_text: '+2')
  end
end
