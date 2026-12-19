# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::ButtonComponent, type: :component do
  it 'renders a primary button in Ruban red by default' do
    render_inline(described_class.new.with_content("Je m'en occupe"))

    expect(page).to have_button("Je m'en occupe", type: 'button')
    expect(page).to have_css('button.bg-ruban.text-white')
  end

  it 'renders a secondary button with an ink border' do
    render_inline(described_class.new(variant: :secondary).with_content("J'y participe"))

    expect(page).to have_css('button.border-encre.bg-white', text: "J'y participe")
    expect(page).to have_no_css('button.bg-ruban')
  end

  it 'renders a text button with an inline SVG icon' do
    render_inline(described_class.new(variant: :text, icon: :link).with_content('Ajouter par lien'))

    expect(page).to have_css('button.text-ruban', text: 'Ajouter par lien')
    expect(page).to have_css('button svg[aria-hidden="true"]')
  end

  it 'renders a compact ink button, for an action next to a field (Envoyer)' do
    render_inline(described_class.new(variant: :ink, type: :submit).with_content('Envoyer'))

    expect(page).to have_css('button.bg-encre.text-papier.rounded-full', text: 'Envoyer')
    expect(page).to have_no_css('button.bg-ruban')
  end

  it 'renders a link when given an href' do
    render_inline(described_class.new(href: '/gifts/new').with_content('Ajouter'))

    expect(page).to have_link('Ajouter', href: '/gifts/new')
    expect(page).to have_no_button
  end

  it 'accepts a submit type' do
    render_inline(described_class.new(type: :submit).with_content('Envoyer'))

    expect(page).to have_button('Envoyer', type: 'submit')
  end

  it 'keeps every variant at least 44 px tall and without drop shadow' do
    %i[primary secondary text].each do |variant|
      render_inline(described_class.new(variant: variant).with_content('Ok'))

      classes = page.find('button')[:class]
      expect(classes).to match(/\bmin-h-11\b/)
      expect(classes).not_to match(/\bshadow/)
    end
  end

  it 'shows a pointer cursor, except when disabled' do
    render_inline(described_class.new(disabled: true).with_content('Ok'))

    expect(page.find('button')[:class]).to include('cursor-pointer', 'disabled:cursor-not-allowed')
    expect(page).to have_button('Ok', disabled: true)
  end

  it 'rejects an unknown variant' do
    expect { described_class.new(variant: :danger) }.to raise_error(ArgumentError, /variant/)
  end

  it 'renders a disabled button, not a clickable link, when disabled with an href' do
    render_inline(described_class.new(href: '/gifts/new', disabled: true).with_content('Ajouter'))

    expect(page).to have_button('Ajouter', disabled: true)
    expect(page).to have_no_link
  end
end
