# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::SegmentedControlComponent, type: :component do
  let(:options) { [%w[me Moi], %w[lea Léa], %w[tom Tom]] }

  it 'renders a radio group with a legend' do
    render_inline(described_class.new(name: 'profile', legend: 'Pour qui', options: options, selected: 'me'))

    expect(page).to have_css('fieldset legend', text: 'Pour qui')
    expect(page).to have_field('Moi', type: 'radio', checked: true)
    expect(page).to have_field('Léa', type: 'radio', checked: false)
    expect(page).to have_field('Tom', type: 'radio', checked: false)
  end

  it 'shares the radio name and keeps ids unique' do
    render_inline(described_class.new(name: 'wish[for]', legend: 'Pour qui', options: options))

    expect(page).to have_css('input[name="wish[for]"]', count: 3)
    ids = page.all('input').pluck(:id)
    expect(ids.uniq.size).to eq(3)
  end

  it 'styles the checked option in encre with targets of at least 44 px' do
    render_inline(described_class.new(name: 'profile', legend: 'Pour qui', options: options))

    label = page.find('label', text: 'Moi')
    expect(label[:class]).to include('peer-checked:bg-encre', 'peer-not-checked:hover:bg-kraft')
    expect(label[:class]).to match(/\bmin-h-11\b/)
    expect(label[:class]).not_to match(/(^|\s)hover:bg-/)
  end

  it 'accepts plain values as options' do
    render_inline(described_class.new(name: 'profile', legend: 'Pour qui', options: %w[Moi Léa]))

    expect(page).to have_field('Moi', type: 'radio')
    expect(page).to have_css('input[value="Léa"]')
  end

  it 'renders the same HTML every time (stable ids, cache and Turbo friendly)' do
    render = -> { render_inline(described_class.new(name: 'profile', legend: 'Pour qui', options: options)).to_html }

    expect(render.call).to eq(render.call)
  end

  it 'accepts an explicit id prefix' do
    render_inline(described_class.new(name: 'profile', legend: 'Pour qui', options: options, id: 'wish_for'))

    expect(page).to have_css('input#wish_for_0 + label[for="wish_for_0"]')
  end
end
