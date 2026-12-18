# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FlashComponent, type: :component, locale: :fr do
  it 'renders nothing when the flash is empty' do
    render_inline(described_class.new(flash: {}))

    expect(page).to have_no_css("[role='status']")
    expect(page).to have_no_css("[role='alert']")
  end

  it 'renders a notice as a success status message' do
    render_inline(described_class.new(flash: { 'notice' => 'Saved' }))

    expect(page).to have_css("[role='status'].bg-sapin", text: 'Saved')
  end

  it 'renders an alert as an error alert' do
    render_inline(described_class.new(flash: { 'alert' => 'Oops' }))

    expect(page).to have_css("[role='alert'].bg-ruban", text: 'Oops')
  end

  it 'renders the reminder and info flashes' do
    render_inline(described_class.new(flash: { 'reminder' => 'Plus que 7 jours', 'info' => 'Lien copié.' }))

    expect(page).to have_css('.bg-beurre', text: 'Plus que 7 jours')
    expect(page).to have_css('.bg-encre', text: 'Lien copié.')
  end

  it 'accepts a title, a sentence and an action (string keys, as stored in the session)' do
    flash = { 'notice' => { 'title' => "C'est réservé", 'body' => 'Elle ne le saura pas.',
                            'action' => { 'label' => 'Annuler', 'href' => '/gifts/1/reservation' } } }
    render_inline(described_class.new(flash: flash))

    expect(page).to have_css('strong', text: "C'est réservé")
    expect(page).to have_text('Elle ne le saura pas.')
    expect(page).to have_link('Annuler', href: '/gifts/1/reservation')
  end

  it 'ignores unknown and blank flash keys' do
    render_inline(described_class.new(flash: { 'timedout' => true, 'notice' => '' }))

    expect(page).to have_no_css('[data-controller="flash"]')
  end

  it 'stacks the messages top right on the web, as a top banner on mobile' do
    render_inline(described_class.new(flash: { 'notice' => 'Saved' }))

    region = page.find('[data-turbo-temporary]')
    expect(region[:class].split).to include('fixed', 'top-3', 'inset-x-2.5', 'sm:top-6', 'sm:right-6', 'sm:w-[400px]')
  end

  it 'keeps only the latest message on mobile, even once it is gone (no :last-child rule)' do
    render_inline(described_class.new(flash: { 'alert' => 'Oops', 'notice' => 'Saved' }))

    expect(page.find("[role='alert']")[:class].split).to include('max-sm:hidden')
    expect(page.find("[role='status']")[:class].split).not_to include('max-sm:hidden')
    expect(page.find('[data-turbo-temporary]')[:class]).not_to include('last-child')
  end

  it 'shows every message in the column when embedded' do
    render_inline(described_class.new(flash: { 'alert' => 'Oops', 'notice' => 'Saved' }, embedded: true))

    expect(page).to have_no_css('.max-sm\\:hidden')
  end

  it 'fits the surrounding column when embedded (auth screens), without floating over the page' do
    render_inline(described_class.new(flash: { 'alert' => 'Oops' }, embedded: true))

    expect(page).to have_css("[role='alert'].bg-ruban", text: 'Oops')
    expect(page).to have_no_css('.fixed')
    expect(page).to have_css('[data-turbo-temporary].flex.flex-col.gap-3')
  end
end
