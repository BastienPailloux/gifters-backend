# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Flash messages', type: :system do
  def emulate_no_hover
    # Headless Chrome on Linux (CI) reports `hover: none`, as a touch screen does.
    page.driver.browser.page.command('Emulation.setTouchEmulationEnabled', enabled: true, maxTouchPoints: 1)
    visit '/styleguide'
  end

  before { visit '/styleguide' }

  after { page.driver.browser.page.command('Emulation.setTouchEmulationEnabled', enabled: false) }

  it 'closes a message with its close button' do
    within('#sg-flash-examples') do
      find("[role='alert']", text: 'Déjà réservé par quelqu’un').find("button[aria-label='Fermer']").click
    end

    expect(page).to have_no_css("[role='alert']", text: 'Déjà réservé par quelqu’un')
  end

  it 'removes a success after its duration, the Beurre bar showing the time left' do
    expect(page).to have_css("#sg-flash-timed [role='status']", text: "C'est réservé")

    using_wait_time(8) { expect(page).to have_no_css("#sg-flash-timed [role='status']") }
  end

  it 'pauses the timer while hovered, whatever hover capability the browser reports' do
    emulate_no_hover
    expect(page.evaluate_script("matchMedia('(hover: hover)').matches")).to be(false)
    find("#sg-flash-timed [role='status']").hover

    state = page.evaluate_script(<<~JS)
      getComputedStyle(document.querySelector("#sg-flash-timed [data-flash-target='timer']")).animationPlayState
    JS
    expect(state).to eq('paused')
  end
end
