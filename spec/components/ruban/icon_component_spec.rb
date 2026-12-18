# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::IconComponent, type: :component do
  it 'renders an inline decorative SVG' do
    render_inline(described_class.new(:gift))

    expect(page).to have_css('svg[aria-hidden="true"] path')
    expect(rendered_content).to include('viewBox="0 0 24 24"')
  end

  it 'uses the current text color' do
    render_inline(described_class.new(:link, size: 18))

    svg = page.find('svg')
    expect(svg[:stroke]).to eq('currentColor')
    expect(svg[:width]).to eq('18')
  end

  it 'rejects an unknown icon' do
    expect { described_class.new(:unicorn) }.to raise_error(ArgumentError, /unicorn/)
  end
end
