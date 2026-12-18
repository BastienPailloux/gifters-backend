# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::FlashComponent, type: :component, locale: :fr do
  it 'renders a success as a status message in Sapin, with a title and a sentence' do
    render_inline(described_class.new(tone: :success, title: "C'est réservé", body: 'Elle ne le saura pas.'))

    expect(page).to have_css("[role='status'].bg-sapin.text-white", text: "C'est réservé")
    expect(page).to have_css('strong', text: "C'est réservé")
    expect(page).to have_css('.text-sapin-pale', text: 'Elle ne le saura pas.')
  end

  it 'renders an error as an alert in Ruban, in white text' do
    render_inline(described_class.new(tone: :error, title: 'Déjà réservé par quelqu’un'))

    expect(page).to have_css("[role='alert'].bg-ruban.text-white", text: 'Déjà réservé par quelqu’un')
  end

  it 'renders a reminder in Beurre and an info in Encre, both as status messages' do
    render_inline(described_class.new(tone: :reminder, title: 'Plus que 7 jours'))
    expect(page).to have_css("[role='status'].bg-beurre.text-encre", text: 'Plus que 7 jours')

    render_inline(described_class.new(tone: :info, title: 'Lien copié.'))
    expect(page).to have_css("[role='status'].bg-encre.text-papier", text: 'Lien copié.')
  end

  it 'shows a decorative icon in a round badge' do
    render_inline(described_class.new(tone: :success, title: 'Ok'))

    expect(page).to have_css('span.rounded-full svg[aria-hidden="true"]')
  end

  it 'has a close button, wired to the flash Stimulus controller' do
    render_inline(described_class.new(tone: :error, title: 'Oups'))

    expect(page).to have_css("[data-controller='flash']")
    expect(page).to have_css("button[type='button'][aria-label='Fermer'][data-action='flash#dismiss']")
  end

  it 'renders an optional action link' do
    render_inline(described_class.new(tone: :reminder, title: 'Plus que 7 jours', action_label: 'Voir',
                                      action_href: '/occasions/1'))

    expect(page).to have_link('Voir', href: '/occasions/1')
  end

  it 'disappears after 5 s for a success or an info, with a Beurre timer bar' do
    %i[success info].each do |tone|
      render_inline(described_class.new(tone: tone, title: 'Ok'))

      expect(page).to have_css("[data-flash-duration-value='5000']")
      expect(page).to have_css("[data-flash-target='timer'].bg-beurre[aria-hidden='true']")
    end
  end

  it 'stays until closed for an error or a reminder' do
    %i[error reminder].each do |tone|
      render_inline(described_class.new(tone: tone, title: 'Oups'))

      expect(page).to have_no_css('[data-flash-duration-value]')
      expect(page).to have_no_css("[data-flash-target='timer']")
    end
  end

  it 'accepts a custom duration, or none' do
    render_inline(described_class.new(tone: :success, title: 'Ok', duration: nil))

    expect(page).to have_no_css("[data-flash-target='timer']")
  end

  it 'keeps the 18 px corners of the charte, without shadow' do
    render_inline(described_class.new(tone: :success, title: 'Ok'))

    expect(page.find("[role='status']")[:class].split).to include('rounded-[18px]')
    expect(rendered_content).not_to match(/\bshadow/)
  end

  it 'accepts extra classes' do
    render_inline(described_class.new(tone: :error, title: 'Oups', classes: 'max-sm:hidden'))

    expect(page.find("[role='alert']")[:class].split).to include('max-sm:hidden', 'bg-ruban')
  end

  it 'rejects an unknown tone' do
    expect { described_class.new(tone: :party, title: 'x') }.to raise_error(ArgumentError, /party/)
  end
end
