# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Home page', type: :system do
  before { allow(NewUi).to receive(:enabled?).and_return(true) }

  it 'displays the new UI home page with Tailwind styles applied' do
    visit root_path

    expect(page).to have_css('h1', text: 'Gifters')
    # Tailwind utility classes are compiled into the stylesheet: the heading is bold.
    font_weight = page.evaluate_script("getComputedStyle(document.querySelector('h1')).fontWeight")
    expect(font_weight.to_i).to be >= 700
  end
end
