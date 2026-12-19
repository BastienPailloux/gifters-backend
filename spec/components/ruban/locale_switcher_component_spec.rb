# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::LocaleSwitcherComponent, type: :component do
  it 'submits the chosen language to PATCH /langue', locale: :fr do
    render_inline(described_class.new)

    form = page.find('form')
    expect(form[:action]).to eq('/langue')
    expect(page).to have_css('form input[name="_method"][value="patch"]', visible: :hidden)
    expect(page).to have_button('Français')
    expect(page).to have_button('English')
    expect(page).to have_css('button[name="locale"][value="fr"]')
    expect(page).to have_css('button[name="locale"][value="en"]')
  end

  it 'names each language in that language, whatever the current locale', locale: :en do
    render_inline(described_class.new)

    expect(page).to have_css('button[lang="fr"]', text: 'Français')
    expect(page).to have_css('button[lang="en"]', text: 'English')
  end

  it 'labels the group in the current locale' do
    I18n.with_locale(:fr) { render_inline(described_class.new) }
    expect(page).to have_css('fieldset legend', text: 'Langue')

    I18n.with_locale(:en) { render_inline(described_class.new) }
    expect(page).to have_css('fieldset legend', text: 'Language')
  end

  it 'marks the current language as pressed', locale: :en do
    render_inline(described_class.new)

    expect(page).to have_css('button[value="en"][aria-pressed="true"]')
    expect(page).to have_css('button[value="fr"][aria-pressed="false"]')
  end

  it 'styles the current language in encre with targets of at least 44 px', locale: :fr do
    render_inline(described_class.new)

    current = page.find('button[value="fr"]')
    other = page.find('button[value="en"]')
    expect(current[:class]).to include('bg-encre', 'text-papier')
    expect(other[:class]).to include('bg-white', 'hover:bg-kraft')
    expect(current[:class]).to match(/\bmin-h-11\b/)
  end
end
