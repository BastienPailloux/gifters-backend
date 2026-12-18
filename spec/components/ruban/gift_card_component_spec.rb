# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::GiftCardComponent, type: :component, locale: :fr do
  let(:card) do
    described_class.new(title: 'Tasse en grès émaillé', price: 32, merchant: 'Atelier Terre')
                   .tap { |component| component.with_status(status: :available) }
  end

  it 'renders the title, the price, the merchant and the status' do
    render_inline(card)

    expect(page).to have_css('article h3', text: 'Tasse en grès émaillé')
    expect(page).to have_css('.tabular-nums', text: "32\u00A0€")
    expect(page).to have_text("32\u00A0€ · Atelier Terre")
    expect(page).to have_css('span', text: 'Disponible')
  end

  it 'shows a gift icon when there is no image' do
    render_inline(card)

    expect(page).to have_css('article .bg-kraft svg[aria-hidden="true"]')
  end

  it 'shows the product image when given one' do
    render_inline(described_class.new(title: 'Tasse', image_url: 'https://example.com/tasse.jpg'))

    expect(page).to have_css('img[src="https://example.com/tasse.jpg"][alt=""]')
  end

  it 'is a link when given an href' do
    render_inline(described_class.new(title: 'Tasse', href: '/gifts/1'))

    expect(page).to have_link(href: '/gifts/1', text: 'Tasse')
  end

  it 'takes its status pill as a slot' do
    render_inline(described_class.new(title: 'Maison de poupée')) do |component|
      component.with_status(status: :shared, collected: 90, goal: 120)
    end

    expect(page).to have_text("À plusieurs · 90\u00A0/\u00A0120\u00A0€")
  end

  it 'renders without price, merchant nor status' do
    render_inline(described_class.new(title: 'Un bon roman'))

    expect(page).to have_css('h3', text: 'Un bon roman')
    expect(page).to have_no_text('€')
  end

  it 'uses 16 px corners and no drop shadow' do
    render_inline(card)

    classes = page.find('article')[:class]
    expect(classes).to include('rounded-ruban')
    expect(classes).not_to include('shadow')
  end

  it 'never breaks the line between the price and the euro sign' do
    render_inline(described_class.new(title: 'Tasse', price: 32))

    expect(rendered_content).to include("32\u00A0€")
  end
end
