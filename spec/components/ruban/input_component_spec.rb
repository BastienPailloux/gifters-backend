# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ruban::InputComponent, type: :component do
  it 'renders a 48 px text input with 16 px corners' do
    render_inline(described_class.new(name: 'note', id: 'note', value: 'Vert d’eau'))

    input = page.find('input#note[name="note"][type="text"][value="Vert d’eau"]')
    expect(input[:class]).to include('h-12', 'rounded-ruban', 'border-trait')
  end

  it 'accepts a type and extra HTML attributes' do
    render_inline(described_class.new(name: 'url', type: :url, placeholder: 'Lien', required: true))

    expect(page).to have_css('input[type="url"][placeholder="Lien"][required]')
  end
end
