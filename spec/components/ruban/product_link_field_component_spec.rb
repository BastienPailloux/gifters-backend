# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::ProductLinkFieldComponent, type: :component, locale: :fr do
  it 'renders a form with a labelled URL field and a submit button' do
    render_inline(described_class.new(url: '/wishes'))

    expect(page).to have_css('form[action="/wishes"][method="post"]')
    expect(page).to have_field('Lien d’un produit', type: 'url', placeholder: 'Coller le lien d’un produit')
    expect(page).to have_button('Ajouter', type: 'submit')
  end

  it 'uses the given param name and value' do
    render_inline(described_class.new(url: '/wishes', name: 'wish[url]', value: 'https://fnac.com/x'))

    expect(page).to have_css('input[name="wish[url]"][value="https://fnac.com/x"][required]')
  end

  it 'keeps the field and the button at least 44 px tall' do
    render_inline(described_class.new(url: '/wishes'))

    expect(page.find('input[type="url"]')[:class]).to match(/\bh-12\b/)
    expect(page.find('button')[:class]).to match(/\bmin-h-11\b/)
  end
end
