# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Styleguide', type: :system do
  it 'renders the charte with the self-hosted fonts' do
    visit '/styleguide'

    expect(page).to have_css('h1', text: 'Charte Ruban')
    expect(page.html).not_to include('fonts.googleapis.com')

    loaded = page.evaluate_async_script(<<~JS)
      const done = arguments[0];
      document.fonts.ready.then(() => done({
        bricolage: document.fonts.check('800 40px "Bricolage Grotesque"'),
        inter: document.fonts.check('400 16px "Inter"'),
        faces: [...document.fonts].filter((f) => f.status === 'loaded').map((f) => f.family)
      }));
    JS
    expect(loaded['faces']).to include('"Bricolage Grotesque"').or include('Bricolage Grotesque')
    expect(loaded['faces']).to include('Inter').or include('"Inter"')
  end

  it 'paints the page in Papier and the text in Encre, with Bricolage titles' do
    visit '/styleguide'

    styles = page.evaluate_script(<<~JS)
      (() => {
        const body = getComputedStyle(document.body);
        const h1 = getComputedStyle(document.querySelector('h1'));
        return { background: body.backgroundColor, color: body.color, family: h1.fontFamily, weight: h1.fontWeight };
      })()
    JS
    expect(styles['background']).to eq('rgb(255, 252, 247)')
    expect(styles['color']).to eq('rgb(27, 23, 34)')
    expect(styles['family']).to start_with('"Bricolage Grotesque"')
    expect(styles['weight']).to eq('800')
  end

  it 'selects an option of the segmented control by clicking its label' do
    visit '/styleguide'

    find('label', text: 'Léa').click

    expect(page).to have_checked_field('Léa', visible: :all)
    expect(page).to have_unchecked_field('Moi', visible: :all)
  end

  it 'shows a pointer cursor on buttons, links styled as buttons and choices' do
    visit '/styleguide'

    cursors = page.evaluate_script(<<~JS)
      ['button', 'form button[type=submit]', 'fieldset label'].map((selector) =>
        getComputedStyle(document.querySelector(selector)).cursor)
    JS
    expect(cursors).to all(eq('pointer'))
  end

  describe 'segmented control contrast' do
    def label_contrast(text)
      label = find('label', text: text)
      label.hover
      colors = page.evaluate_script(<<~JS)
        (() => {
          const style = getComputedStyle([...document.querySelectorAll('label')].find((l) => l.textContent.trim() === '#{text}'));
          return [style.color, style.backgroundColor];
        })()
      JS
      Ruban::Palette.contrast(*colors.map { |rgb| rgb_to_hex(rgb) })
    end

    def rgb_to_hex(rgb)
      channels = rgb.scan(/\d+/).first(3).map { |channel| channel.to_i.to_s(16).rjust(2, '0') }
      "##{channels.join}"
    end

    it 'keeps the checked option readable when focused and hovered' do
      visit '/styleguide'
      find('label', text: 'Léa').click # checks and focuses the radio

      expect(label_contrast('Léa')).to be >= 4.5
    end

    it 'keeps an unchecked option readable when hovered' do
      visit '/styleguide'

      expect(label_contrast('Tom')).to be >= 4.5
    end
  end
end
