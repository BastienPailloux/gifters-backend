# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::PillComponent, type: :component do
  it 'renders a rounded pill with an outline tone by default' do
    render_inline(described_class.new.with_content('Pour Léa · Noël'))

    expect(page).to have_css('span.rounded-full.border-trait.bg-white.text-encre', text: 'Pour Léa · Noël')
  end

  {
    ruban: 'span.bg-ruban-pale.text-ruban-encre',
    beurre: 'span.bg-beurre.text-encre',
    sapin: 'span.bg-sapin-pale.text-sapin',
    kraft: 'span.bg-kraft.text-encre'
  }.each do |tone, selector|
    it "renders the #{tone} tone" do
      render_inline(described_class.new(tone: tone).with_content('Ok'))

      expect(page).to have_css(selector, text: 'Ok')
    end
  end

  it 'has a small size for dense lists' do
    render_inline(described_class.new(size: :sm).with_content('À acheter'))

    expect(page.find('span')[:class]).to include('text-xs')
  end

  it 'rejects an unknown tone' do
    expect { described_class.new(tone: :pink) }.to raise_error(ArgumentError, /tone/)
  end
end
