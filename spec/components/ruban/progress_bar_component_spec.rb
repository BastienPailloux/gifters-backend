# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::ProgressBarComponent, type: :component do
  it 'renders an accessible progress bar' do
    render_inline(described_class.new(value: 90, max: 120, label: 'Cagnotte'))

    bar = page.find('[role="progressbar"]')
    expect(bar[:'aria-label']).to eq('Cagnotte')
    expect(bar[:'aria-valuenow']).to eq('90')
    expect(bar[:'aria-valuemin']).to eq('0')
    expect(bar[:'aria-valuemax']).to eq('120')
    expect(page).to have_css('[role="progressbar"] > span.bg-ruban[style="width: 75%"]')
  end

  it 'caps the fill and the announced value at the maximum' do
    render_inline(described_class.new(value: 150, max: 120, label: 'Cagnotte'))

    expect(page).to have_css('span[style="width: 100%"]')
    expect(page.find('[role="progressbar"]')[:'aria-valuenow']).to eq('120')
  end

  it 'never announces a negative value' do
    render_inline(described_class.new(value: -5, max: 120, label: 'Cagnotte'))

    expect(page.find('[role="progressbar"]')[:'aria-valuenow']).to eq('0')
  end

  it 'never goes below 0%, even with a zero max' do
    render_inline(described_class.new(value: 3, max: 0, label: 'Cagnotte'))

    expect(page).to have_css('span[style="width: 0%"]')
    bar = page.find('[role="progressbar"]')
    expect([bar[:'aria-valuenow'], bar[:'aria-valuemax']]).to eq(%w[0 0])
  end

  it 'is a block-level span, so it can sit inside inline elements such as a pill' do
    render_inline(described_class.new(value: 1, max: 2, label: 'Cagnotte'))

    expect(page).to have_css('span.block[role="progressbar"]')
    expect(page).to have_no_css('div')
  end

  it 'has an encre tone for beurre surfaces' do
    render_inline(described_class.new(value: 4, max: 9, label: 'Cadeaux', tone: :encre))

    expect(page).to have_css('[role="progressbar"].bg-encre\/15 > span.bg-encre')
  end

  it 'is decorative without a label' do
    render_inline(described_class.new(value: 1, max: 2))

    expect(page).to have_css('span[aria-hidden="true"]')
    expect(page).to have_no_css('[role="progressbar"]')
  end

  it 'has an extra small size for gauges inside pills' do
    render_inline(described_class.new(value: 1, max: 2, size: :xs))

    expect(page.find('span[aria-hidden="true"]')[:class]).to include('h-1.5', 'w-10')
  end
end
