# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::StatusPillComponent, type: :component, locale: :fr do
  it 'renders the available status' do
    render_inline(described_class.new(status: :available))

    expect(page).to have_css('span.border-trait.bg-white', text: 'Disponible')
  end

  it 'renders the reserved-by-me status in pale ruban' do
    render_inline(described_class.new(status: :reserved_by_me))

    expect(page).to have_css('span.bg-ruban-pale.text-ruban-encre', text: 'Réservé par toi')
  end

  it 'renders the reserved status (by someone else) in kraft' do
    render_inline(described_class.new(status: :reserved))

    expect(page).to have_css('span.bg-kraft.text-encre', text: 'Réservé')
  end

  it 'renders the bought status in sapin' do
    render_inline(described_class.new(status: :bought))

    expect(page).to have_css('span.bg-sapin-pale.text-sapin', text: 'Acheté')
  end

  it 'renders a shared gift with its amounts in tabular figures and a gauge' do
    render_inline(described_class.new(status: :shared, collected: 60, goal: 120))

    expect(page).to have_css('span.bg-beurre', text: "À plusieurs · 60\u00A0/\u00A0120\u00A0€")
    expect(page).to have_css('.tabular-nums', text: "60\u00A0/\u00A0120\u00A0€")
    expect(page).to have_css('span.bg-beurre > span[aria-hidden="true"] > span[style="width: 50%"]')
    expect(page).to have_no_css('span div')
  end

  it 'keeps decimal amounts' do
    render_inline(described_class.new(status: :shared, collected: 12.5, goal: 40))

    expect(page).to have_text("12,5\u00A0/\u00A040\u00A0€")
  end

  it 'requires the amounts for a shared gift' do
    expect { described_class.new(status: :shared) }.to raise_error(ArgumentError, /goal/)
  end

  it 'rejects an unknown status' do
    expect { described_class.new(status: :lost) }.to raise_error(ArgumentError, /status/)
  end

  it 'is translated in English' do
    I18n.with_locale(:en) { render_inline(described_class.new(status: :reserved_by_me)) }

    expect(page).to have_text('Reserved by you')
  end

  it 'keeps the amounts on one line with non-breaking spaces' do
    render_inline(described_class.new(status: :shared, collected: 1200, goal: 1500))

    expect(rendered_content).to include("1\u202F200\u00A0/\u00A01\u202F500\u00A0€")
  end
end
